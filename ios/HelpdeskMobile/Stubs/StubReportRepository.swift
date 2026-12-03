import Foundation
@preconcurrency import Shared

// Saved templates kept in memory until the shared module ships repository implementations (S5).
final class StubReportRepository: NSObject, ReportRepository, @unchecked Sendable {
    private let lock = NSLock()
    private var templates: [ReportTemplate] = StubData.reportTemplates
    private let templatesFlow = StubLiveFlow(StubData.reportTemplates as NSArray)

    func observeTemplates() -> SkieSwiftFlow<[ReportTemplate]> {
        stubLiveFlow(templatesFlow)
    }

    func __getTemplate(id: Int64) async throws -> ReportTemplate? {
        lock.withLock { templates.first { $0.id == id } }
    }

    func __saveTemplate(name: String, config: ReportConfig, id: KotlinLong?) async throws -> KotlinLong {
        let saved = lock.withLock {
            let rowId = id?.int64Value ?? ((templates.map(\.id).max() ?? 0) + 1)
            let template = ReportTemplate(id: rowId, name: name, config: config, updatedAt: KotlinInstant.from(.now))
            templates.removeAll { $0.id == rowId }
            templates.insert(template, at: 0)
            return (rowId, templates)
        }
        templatesFlow.send(saved.1 as NSArray)
        return KotlinLong(value: saved.0)
    }

    func __deleteTemplate(id: Int64) async throws {
        let remaining = lock.withLock {
            templates.removeAll { $0.id == id }
            return templates
        }
        templatesFlow.send(remaining as NSArray)
    }
}

// Canned report rows until the shared module ships repository implementations (S5).
final class StubReportDataRepository: NSObject, ReportDataRepository, @unchecked Sendable {
    func runReport(query: any ReportQuery) -> SkieSwiftFlow<Shared.Result<any ReportData>> {
        let data: any ReportData = if let summary = query as? ReportQuerySummary {
            ReportDataSummary(
                rows: StubData.summaryLabels.enumerated().map { index, label in
                    SummaryRow(label: label, values: summary.sources.map { _ in KotlinDouble(value: Double(12 - index * 3)) })
                },
                ignoredFilters: []
            )
        } else {
            ReportDataDetail(tickets: StubData.tickets, serverTotal: Int32(StubData.tickets.count), truncated: false)
        }
        return stubFlow(stubLoading(), ResultSuccess(data: data))
    }

    func __distinctValues(frappeField: String) async throws -> Shared.Result<NSArray> {
        try await Task.sleep(for: .milliseconds(300))
        return ResultSuccess(data: ["Northwind Traders", "Contoso Retail", "Fabrikam Logistics"] as NSArray)
    }
}

// Stand-in for ReportQueryBuilder, ReportEngine and ReportExporter: projects rows with no filtering,
// sorting or grouping, which stay in shared.
struct StubReportPipeline: ReportPipeline {
    func query(for config: ReportConfig) -> any ReportQuery {
        let shape = "\(config.mode.name)|\(config.filters)|\(config.dateRange.name)|\(String(describing: config.customStart))|\(String(describing: config.customEnd))"
        guard config.mode == .summary else {
            return ReportQueryDetail(filters: shape, orderBy: "", limit: DETAIL_ROW_CAP)
        }
        return ReportQuerySummary(
            fields: config.aggregates.map(\.label).joined(separator: ","),
            filters: shape,
            groupBy: config.groupBy?.frappeField,
            orderBy: config.sortDirection.name,
            groupField: config.groupBy?.frappeField,
            sources: config.aggregates.map { _ in AggregateSource(sumAlias: nil, countAlias: nil) },
            fanOutAssignees: false,
            ignoredFilters: []
        )
    }

    func result(config: ReportConfig, data: any ReportData) -> ReportResult {
        switch onEnum(of: data) {
        case let .detail(detail):
            let rows = detail.tickets.map { ticket in config.columns.map { $0.display(t: ticket) } }
            return ReportResult(
                headers: config.columns.map(\.label),
                groups: [ReportGroup(label: nil, rows: rows)],
                totalRows: Int32(rows.count),
                serverTotal: KotlinInt(value: detail.serverTotal),
                truncated: detail.truncated,
                chart: [],
                ignoredFilters: []
            )
        case let .summary(summary):
            let rows = summary.rows.map { row in
                [row.label] + row.values.map { ($0 as? KotlinDouble).map { formatNumber(v: $0.doubleValue) } ?? "-" }
            }
            let chart = config.chartType == .none ? [] : summary.rows.compactMap { row in
                (row.values.first as? KotlinDouble).map { ChartPoint(label: row.label, value: $0.doubleValue) }
            }
            return ReportResult(
                headers: [config.groupBy?.label ?? "Group"] + config.aggregates.map(\.label),
                groups: [ReportGroup(label: nil, rows: rows)],
                totalRows: Int32(rows.count),
                serverTotal: nil,
                truncated: false,
                chart: chart,
                ignoredFilters: summary.ignoredFilters
            )
        }
    }

    func csvText(_ result: ReportResult) -> String {
        let lines = [result.headers] + result.groups.flatMap { group in
            (group.label.map { [[$0]] } ?? []) + group.rows
        }
        return lines.map { $0.joined(separator: ",") }.joined(separator: "\r\n") + "\r\n"
    }
}
