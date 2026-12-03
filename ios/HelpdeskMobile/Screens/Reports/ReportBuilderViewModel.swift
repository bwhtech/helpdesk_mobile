import Foundation
import Observation
@preconcurrency import Shared

// Choices for the filter sheet's value field, for whichever column it is showing.
struct FilterOptionsState {
    var column: ReportColumn?
    var options: [FilterOption] = []
    var isLoading = false
}

struct ReportBuilderMessage: Equatable {
    let id = UUID()
    let text: String
}

@Observable
@MainActor
final class ReportBuilderViewModel {
    private(set) var config = ReportConfig.Fields().config
    private(set) var result: ReportResult?
    private(set) var isLoading = true
    private(set) var templateName = ""
    private(set) var filterOptions = FilterOptionsState()
    private var runError: String?
    private var templateError: String?
    var message: ReportBuilderMessage?

    var error: String? { templateError ?? runError }

    private let reportDataRepository: any ReportDataRepository
    private let reportRepository: any ReportRepository
    private let agentRepository: any AgentRepository
    private let pipeline: any ReportPipeline
    private var templateId: Int64?
    private var started = false
    private var data: (any ReportData)?
    private var runningQuery: (any ReportQuery)?
    private var runTask: Task<Void, Never>?
    private var resultTask: Task<Void, Never>?
    private var filterOptionsTask: Task<Void, Never>?

    init(
        reportDataRepository: any ReportDataRepository,
        reportRepository: any ReportRepository,
        agentRepository: any AgentRepository,
        pipeline: any ReportPipeline
    ) {
        self.reportDataRepository = reportDataRepository
        self.reportRepository = reportRepository
        self.agentRepository = agentRepository
        self.pipeline = pipeline
    }

    // Populates the builder from a saved template, once per screen instance, then runs the report.
    func start(templateId: Int64?) async {
        guard !started else { return }
        started = true
        if let templateId, let template = try? await reportRepository.getTemplate(id: templateId) {
            if let saved = template.config {
                config = saved
                self.templateId = template.id
                templateName = template.name
            } else {
                templateError = "This saved report can't be opened"
            }
        }
        run()
    }

    func setMode(_ mode: ReportMode) {
        guard mode != config.mode else { return }
        edit { fields in
            fields.mode = mode
            // A summary can only group on a column the server knows how to bucket.
            if mode == .summary, !ReportColumn.companion.groupable.contains(where: { $0 == fields.groupBy }) {
                fields.groupBy = .status
            }
        }
    }

    func setColumns(_ columns: [ReportColumn]) {
        guard !columns.isEmpty else { return }
        edit { $0.columns = columns }
    }

    func toggleColumn(_ column: ReportColumn) {
        edit { fields in
            if !fields.columns.contains(column) {
                fields.columns.append(column)
            } else if fields.columns.count > 1 {
                fields.columns.removeAll { $0 == column }
            }
        }
    }

    // Fills the filter sheet's value picker. Cheap and cached for all but the first call.
    func loadFilterOptions(_ column: ReportColumn) {
        guard filterOptions.column != column else { return }
        filterOptionsTask?.cancel()
        switch onEnum(of: column.valueSource()) {
        case let .fixed(fixed):
            filterOptions = FilterOptionsState(column: column, options: fixed.options)
        case .typed:
            filterOptions = FilterOptionsState(column: column)
        case .agents:
            filterOptions = FilterOptionsState(column: column, isLoading: true)
            filterOptionsTask = Task {
                let options = await agentOptions()
                guard !Task.isCancelled else { return }
                filterOptions = FilterOptionsState(column: column, options: options)
            }
        case let .distinct(distinct):
            filterOptions = FilterOptionsState(column: column, isLoading: true)
            let frappeField = distinct.frappeField
            filterOptionsTask = Task {
                let options = await distinctOptions(frappeField)
                guard !Task.isCancelled else { return }
                filterOptions = FilterOptionsState(column: column, options: options)
            }
        }
    }

    func addFilter(_ filter: ReportFilter) {
        edit { $0.filters.append(filter) }
    }

    func updateFilter(at index: Int, _ filter: ReportFilter) {
        edit { $0.filters[index] = filter }
    }

    func removeFilter(at index: Int) {
        edit { $0.filters.remove(at: index) }
    }

    func addAggregate(_ aggregate: ReportAggregate) {
        edit { $0.aggregates.append(aggregate) }
    }

    func removeAggregate(at index: Int) {
        guard config.aggregates.count > 1 else { return }
        edit { $0.aggregates.remove(at: index) }
    }

    func setChartType(_ chartType: ChartType) {
        edit { $0.chartType = chartType }
    }

    func setGroupBy(_ column: ReportColumn?) {
        edit { $0.groupBy = column }
    }

    func setSortBy(_ column: ReportColumn?) {
        edit { $0.sortBy = column }
    }

    func toggleSortDirection() {
        edit { $0.sortDirection = $0.sortDirection == .asc ? .desc : .asc }
    }

    func setDateRange(_ preset: DateRangePreset) {
        edit { $0.dateRange = preset }
    }

    func setCustomRange(start: Kotlinx_datetimeLocalDate, end: Kotlinx_datetimeLocalDate) {
        edit { fields in
            fields.dateRange = .custom
            fields.customStart = start
            fields.customEnd = end
        }
    }

    func saveTemplate(name: String) async {
        guard let savedId = try? await reportRepository.saveTemplate(name: name, config: config, id: templateId.map { KotlinLong(value: $0) }) else {
            return
        }
        templateId = savedId.int64Value
        templateName = name
        message = ReportBuilderMessage(text: "Report saved")
    }

    var csvText: @Sendable (ReportResult) -> String {
        let pipeline = pipeline
        return { pipeline.csvText($0) }
    }

    private func edit(_ change: (inout ReportConfig.Fields) -> Void) {
        var fields = ReportConfig.Fields(config)
        change(&fields)
        config = fields.config
        run()
    }

    // Only the query shape reaches the network; picking columns reprojects rows already fetched.
    private func run() {
        let query = pipeline.query(for: config)
        if let runningQuery, (runningQuery as AnyObject).isEqual(query) {
            rebuildResult()
            return
        }
        runningQuery = query
        runTask?.cancel()
        runTask = Task {
            for await outcome in reportDataRepository.runReport(query: query) {
                guard !Task.isCancelled else { return }
                switch onEnum(of: outcome) {
                case let .success(success):
                    data = success.data
                    isLoading = false
                    runError = nil
                    rebuildResult()
                case let .error(failure):
                    isLoading = false
                    runError = failure.exception.message ?? "Failed to run this report"
                case .loading:
                    // Detail and summary rows are not interchangeable, so drop the old shape.
                    isLoading = true
                    data = nil
                    result = nil
                }
            }
        }
    }

    private func rebuildResult() {
        resultTask?.cancel()
        guard let data else {
            result = nil
            return
        }
        nonisolated(unsafe) let rows = data
        let config = config
        let pipeline = pipeline
        resultTask = Task {
            let built = await Task.detached { pipeline.result(config: config, data: rows) }.value
            guard !Task.isCancelled else { return }
            result = built
        }
    }

    private func agentOptions() async -> [FilterOption] {
        for await loaded in agentRepository.getAgents() {
            switch onEnum(of: loaded) {
            case .loading:
                continue
            case let .success(success):
                return (success.data as? [Agent] ?? []).map { FilterOption(value: $0.email, label: $0.name) }
            case .error:
                return []
            }
        }
        return []
    }

    private func distinctOptions(_ frappeField: String) async -> [FilterOption] {
        guard let loaded = try? await reportDataRepository.distinctValues(frappeField: frappeField),
              case let .success(success) = onEnum(of: loaded) else { return [] }
        return (success.data as? [String] ?? []).map { FilterOption(value: $0, label: $0) }
    }
}

extension ReportConfig {
    // Kotlin's data class copy() with every argument spelled out, so one field can change at a time.
    struct Fields {
        var columns = ReportConfig.companion.DEFAULT_COLUMNS
        var filters: [ReportFilter] = []
        var groupBy: ReportColumn?
        var sortBy: ReportColumn? = .created
        var sortDirection: SortDirection = .desc
        var dateRange: DateRangePreset = .last30
        var mode: ReportMode = .detail
        var aggregates = ReportConfig.companion.DEFAULT_AGGREGATES
        var chartType: ChartType = .none
        var customStart: Kotlinx_datetimeLocalDate?
        var customEnd: Kotlinx_datetimeLocalDate?

        init() {}

        init(_ config: ReportConfig) {
            columns = config.columns
            filters = config.filters
            groupBy = config.groupBy
            sortBy = config.sortBy
            sortDirection = config.sortDirection
            dateRange = config.dateRange
            mode = config.mode
            aggregates = config.aggregates
            chartType = config.chartType
            customStart = config.customStart
            customEnd = config.customEnd
        }

        var config: ReportConfig {
            ReportConfig(
                columns: columns,
                filters: filters,
                groupBy: groupBy,
                sortBy: sortBy,
                sortDirection: sortDirection,
                dateRange: dateRange,
                mode: mode,
                aggregates: aggregates,
                chartType: chartType,
                customStart: customStart,
                customEnd: customEnd
            )
        }
    }
}
