import SwiftUI
@preconcurrency import Shared

private let previewRowCap = 60

struct ReportBuilderScreen: View {
    let templateId: Int64?
    @State private var viewModel: ReportBuilderViewModel
    @State private var filterEditor: FilterEditor?
    @State private var showsAggregateSheet = false
    @State private var showsDateSheet = false
    @State private var showsPreview = false
    @State private var showsSaveAlert = false
    @State private var draftName = ""
    @Environment(\.appColors) private var colors
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        templateId: Int64?,
        reportDataRepository: any ReportDataRepository,
        reportRepository: any ReportRepository,
        agentRepository: any AgentRepository,
        pipeline: ReportPipeline
    ) {
        self.templateId = templateId
        _viewModel = State(initialValue: ReportBuilderViewModel(
            reportDataRepository: reportDataRepository,
            reportRepository: reportRepository,
            agentRepository: agentRepository,
            pipeline: pipeline
        ))
    }

    private var config: ReportConfig { viewModel.config }
    private var isSummary: Bool { config.mode == .summary }
    private var reportName: String { viewModel.templateName.isEmpty ? "Tickets report" : viewModel.templateName }
    private var hasRows: Bool { (viewModel.result?.totalRows ?? 0) > 0 }

    var body: some View {
        form
            .scrollContentBackground(.hidden)
            .background(colors.surface)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    ReportTitle(title: viewModel.templateName.isEmpty ? "New report" : viewModel.templateName, subtitle: headerSubtitle)
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                if viewModel.isLoading {
                    ProgressView()
                        .progressViewStyle(.linear)
                        .accessibilityLabel("Running report")
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: Spacing.sm) {
                    if let message = viewModel.message {
                        Toast(message: message.text, trigger: message) { viewModel.message = nil }
                    }
                    bottomBar
                }
            }
            .sheet(item: $filterEditor) { editor in
                ReportFilterSheet(
                    // A summary is computed by the server, which can only filter its own columns.
                    columns: isSummary ? ReportColumn.companion.serverFilterable : ReportColumn.allCases,
                    initial: editor.filter,
                    optionsState: viewModel.filterOptions,
                    onColumnChange: viewModel.loadFilterOptions,
                    onSubmit: { filter in
                        if let index = editor.index {
                            viewModel.updateFilter(at: index, filter)
                        } else {
                            viewModel.addFilter(filter)
                        }
                    }
                )
            }
            .sheet(isPresented: $showsAggregateSheet) {
                ReportAggregateSheet(onAdd: viewModel.addAggregate)
            }
            .sheet(isPresented: $showsDateSheet) {
                DateRangeSheet(initialStart: config.customStart, initialEnd: config.customEnd) { start, end in
                    viewModel.setCustomRange(start: start, end: end)
                }
            }
            .fullScreenCover(isPresented: $showsPreview) {
                if let result = viewModel.result {
                    ReportPreviewScreen(result: result, reportName: reportName, csvText: viewModel.csvText)
                }
            }
            .alert("Save report", isPresented: $showsSaveAlert) {
                TextField("Report name", text: $draftName)
                Button("Cancel", role: .cancel) {}
                Button("Save") {
                    let name = draftName.trimmingCharacters(in: .whitespaces)
                    Task { await viewModel.saveTemplate(name: name) }
                }
                .disabled(draftName.trimmingCharacters(in: .whitespaces).isEmpty)
            } message: {
                Text("Saved reports appear in the Reports list for quick reuse.")
            }
            .animation(reduceMotion ? nil : .default, value: viewModel.message)
            .task { await viewModel.start(templateId: templateId) }
    }

    private var form: some View {
        Form {
            if let error = viewModel.error {
                NoticeRow(text: error, container: colors.errorContainer, content: colors.onErrorContainer)
            }

            Section {
                Picker("Report type", selection: Binding(get: { config.mode }, set: { viewModel.setMode($0) })) {
                    ForEach(ReportMode.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            Section("Date range") {
                Picker("Created", selection: Binding(get: { config.dateRange }, set: { pickDateRange($0) })) {
                    ForEach(DateRangePreset.allCases, id: \.self) { preset in
                        Text(preset == .custom && config.dateRange == .custom ? dateRangeLabel : preset.label).tag(preset)
                    }
                }
                if config.dateRange == .custom {
                    Button("Change dates") { showsDateSheet = true }
                }
            }

            if isSummary {
                measuresSection
            } else {
                Section("Columns") {
                    NavigationLink {
                        ReportColumnsScreen(
                            selected: config.columns,
                            onToggle: viewModel.toggleColumn,
                            onSetColumns: viewModel.setColumns
                        )
                    } label: {
                        LabeledContent("Columns", value: "\(config.columns.count) of \(ReportColumn.allCases.count) shown")
                    }
                }
            }

            filtersSection
            groupAndSortSection

            if isSummary {
                Section("Chart") {
                    Picker("Chart", selection: Binding(get: { config.chartType }, set: { viewModel.setChartType($0) })) {
                        ForEach(ChartType.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                }
            }

            if let ignored = viewModel.result?.ignoredFilters, !ignored.isEmpty {
                NoticeRow(
                    text: "Summaries run on the server, which can't filter on \(ignored.map(\.label).joined(separator: ", ")). That filter was not applied.",
                    container: colors.tertiaryContainer,
                    content: colors.onTertiaryContainer
                )
            }

            if let result = viewModel.result, result.truncated {
                NoticeRow(
                    text: "This report pulls at most \(DETAIL_ROW_CAP.formatted()) tickets, and \((result.serverTotal?.intValue ?? 0).formatted()) match. "
                        + "Narrow the date range, add a filter, or switch to Summary to cover them all.",
                    container: colors.tertiaryContainer,
                    content: colors.onTertiaryContainer
                )
            }

            if let result = viewModel.result, config.chartType != .none, result.chart.contains(where: { $0.value > 0 }) {
                Section {
                    if config.chartType == .bar {
                        ReportBarChart(points: result.chart)
                    } else {
                        ReportDonutChart(points: result.chart)
                    }
                }
            }

            previewSection
        }
    }

    private var measuresSection: some View {
        Section("Measures") {
            ForEach(Array(config.aggregates.enumerated()), id: \.offset) { index, aggregate in
                HStack {
                    Text(aggregate.label)
                    Spacer()
                    if config.aggregates.count > 1 {
                        RemoveButton(label: "Remove measure") { viewModel.removeAggregate(at: index) }
                    }
                }
            }
            Button("Add measure", systemImage: "plus") { showsAggregateSheet = true }
        }
    }

    private var filtersSection: some View {
        Section("Filters") {
            if config.filters.isEmpty {
                Label("Every ticket in the date range is included.", systemImage: "line.3.horizontal.decrease.circle")
                    .foregroundStyle(colors.onSurfaceVariant)
            }
            ForEach(Array(config.filters.enumerated()), id: \.offset) { index, filter in
                HStack {
                    Button {
                        filterEditor = FilterEditor(index: index, filter: filter)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(filter.column.label)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(colors.onSurface)
                            Text("\(filter.operator.label) \"\(filter.value)\"")
                                .font(.footnote)
                                .foregroundStyle(colors.onSurfaceVariant)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Edit filter")
                    RemoveButton(label: "Remove filter") { viewModel.removeFilter(at: index) }
                }
            }
            Button("Add filter", systemImage: "plus") { filterEditor = FilterEditor(index: nil, filter: nil) }
        }
    }

    private var groupAndSortSection: some View {
        Section("Group & sort") {
            Picker("Group by", selection: Binding(get: { config.groupBy }, set: { viewModel.setGroupBy($0) })) {
                Text("None").tag(ReportColumn?.none)
                ForEach(groupOptions, id: \.self) { Text($0.label).tag(ReportColumn?.some($0)) }
            }
            if !isSummary {
                Picker("Sort by", selection: Binding(get: { config.sortBy }, set: { viewModel.setSortBy($0) })) {
                    Text("None").tag(ReportColumn?.none)
                    ForEach(ReportColumn.allCases, id: \.self) { Text($0.label).tag(ReportColumn?.some($0)) }
                }
            }
            Button(action: viewModel.toggleSortDirection) {
                LabeledContent(isSummary ? "Order" : "Direction") {
                    Label(sortLabel, systemImage: "arrow.up.arrow.down")
                }
            }
            .disabled(!isSummary && config.sortBy == nil)
        }
    }

    private var previewSection: some View {
        Section {
            if viewModel.isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 160)
            } else if let result = viewModel.result, result.totalRows > 0 {
                ScrollView(.horizontal) {
                    ReportTable(result: result, columnWidth: 132, cellLineLimit: 1, rowCap: previewRowCap)
                }
                .listRowInsets(EdgeInsets())
                if result.totalRows > previewRowCap {
                    Text("Showing the first \(previewRowCap) of \(result.totalRows) rows; export to get them all.")
                        .font(.footnote)
                        .foregroundStyle(colors.onSurfaceVariant)
                }
            } else {
                ContentUnavailableView(
                    "Nothing to show yet",
                    systemImage: "tablecells",
                    description: Text("No ticket matches this date range and these filters.")
                )
            }
        } header: {
            HStack {
                Text("Preview")
                Spacer()
                if hasRows {
                    Button("Open full") { showsPreview = true }
                        .textCase(nil)
                }
            }
        }
    }

    private var bottomBar: some View {
        HStack(spacing: Spacing.sm) {
            Button {
                draftName = viewModel.templateName
                showsSaveAlert = true
            } label: {
                Label("Save", systemImage: "square.and.arrow.down")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            Button {
                showsPreview = true
            } label: {
                Label("Preview & export", systemImage: "eye")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!hasRows)
            .layoutPriority(1)
        }
        .controlSize(.large)
        .buttonBorderShape(.capsule)
        .padding(Spacing.base)
        .background(.bar)
    }

    private var groupOptions: [ReportColumn] {
        isSummary ? ReportColumn.companion.groupable : ReportColumn.allCases.filter { $0.type == .text || $0.type == .bool }
    }

    private var sortLabel: String {
        switch (isSummary, config.sortDirection) {
        case (true, .asc): "Lowest first"
        case (true, _): "Highest first"
        case (false, .asc): "Asc"
        case (false, _): "Desc"
        }
    }

    private var dateRangeLabel: String {
        guard config.dateRange == .custom, let start = config.customStart, let end = config.customEnd else {
            return config.dateRange.label
        }
        return "\(start) to \(end)"
    }

    private var headerSubtitle: String {
        let rows = Int(viewModel.result?.totalRows ?? 0)
        let shape = isSummary ? "group" : "ticket"
        let counted = rows == 1 ? "1 \(shape)" : "\(rows.formatted()) \(shape)s"
        return "\(counted), \(dateRangeLabel.lowercased())"
    }

    private func pickDateRange(_ preset: DateRangePreset) {
        if preset == .custom {
            showsDateSheet = true
        } else {
            viewModel.setDateRange(preset)
        }
    }
}

private struct NoticeRow: View {
    let text: String
    let container: Color
    let content: Color

    var body: some View {
        Label(text, systemImage: "info.circle")
            .font(.subheadline)
            .foregroundStyle(content)
            .listRowBackground(container)
    }
}

private struct RemoveButton: View {
    let label: String
    let action: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark.circle.fill")
                .font(.title3)
                .foregroundStyle(colors.onSurfaceVariant)
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(label)
    }
}
