import SwiftUI
@preconcurrency import Shared

private let valueMenuCap = 50
private let valueSearchThreshold = 8

// `index` is nil while adding; set while editing the filter at that position.
struct FilterEditor: Identifiable {
    let id = UUID()
    let index: Int?
    let filter: ReportFilter?
}

struct ReportFilterSheet: View {
    let columns: [ReportColumn]
    let initial: ReportFilter?
    let optionsState: FilterOptionsState
    let onColumnChange: (ReportColumn) -> Void
    let onSubmit: (ReportFilter) -> Void
    @State private var column: ReportColumn
    @State private var operation: FilterOperator_
    @State private var value: String
    @State private var dateValue: Date
    @Environment(\.dismiss) private var dismiss

    init(
        columns: [ReportColumn],
        initial: ReportFilter?,
        optionsState: FilterOptionsState,
        onColumnChange: @escaping (ReportColumn) -> Void,
        onSubmit: @escaping (ReportFilter) -> Void
    ) {
        self.columns = columns
        self.initial = initial
        self.optionsState = optionsState
        self.onColumnChange = onColumnChange
        self.onSubmit = onSubmit
        _column = State(initialValue: initial?.column ?? columns.first ?? .status)
        _operation = State(initialValue: initial?.operator ?? .equals)
        _value = State(initialValue: initial?.value ?? "")
        _dateValue = State(initialValue: initial.flatMap { isoDay.date(from: $0.value) } ?? .now)
    }

    private var picking: Bool { column.offersOptions(operator: operation) }

    private var options: [FilterOption] {
        optionsState.column == column ? optionsState.options : []
    }

    private var submittedValue: String {
        column.type == .date ? isoDay.string(from: dateValue) : value.trimmingCharacters(in: .whitespaces)
    }

    private var isValid: Bool {
        let trimmed = submittedValue
        guard !trimmed.isEmpty else { return false }
        return column.type != .number || Double(trimmed) != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Field", selection: $column) {
                        ForEach(columns, id: \.self) { Text($0.label).tag($0) }
                    }
                    Picker("Condition", selection: $operation) {
                        ForEach(FilterOperator_.companion.forType(type: column.type), id: \.self) { Text($0.label).tag($0) }
                    }
                }
                Section("Value") {
                    valueField
                }
            }
            .navigationTitle(initial == nil ? "Add filter" : "Edit filter")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: column) { _, picked in
                operation = FilterOperator_.companion.forType(type: picked.type).first ?? .equals
                value = ""
            }
            .onChange(of: operation) { _, _ in value = "" }
            .task(id: column) { onColumnChange(column) }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(initial == nil ? "Add" : "Save") {
                        onSubmit(ReportFilter(column: column, operator: operation, value: submittedValue))
                        dismiss()
                    }
                    .disabled(!isValid)
                }
            }
        }
    }

    @ViewBuilder
    private var valueField: some View {
        if picking && optionsState.isLoading && optionsState.column == column {
            HStack(spacing: Spacing.sm) {
                ProgressView()
                Text("Loading \(column.label.lowercased()) values...")
                    .foregroundStyle(.secondary)
            }
        } else if picking && options.count > valueSearchThreshold {
            NavigationLink {
                ValueSearchList(options: options, selected: $value)
            } label: {
                LabeledContent("Value", value: options.first { $0.value == value }?.label ?? (value.isEmpty ? "Pick a value" : value))
            }
        } else if picking && !options.isEmpty {
            Picker("Value", selection: $value) {
                if value.isEmpty { Text("Pick a value").tag("") }
                ForEach(options, id: \.value) { Text($0.label).tag($0.value) }
            }
        } else {
            switch column.type {
            case .date:
                DatePicker("Value", selection: $dateValue, displayedComponents: .date)
            case .number:
                TextField("Enter a number", text: $value)
                    .keyboardType(.decimalPad)
            case .bool:
                TextField("Yes or No", text: $value)
            default:
                TextField("Enter a value", text: $value)
                    .textInputAutocapitalization(.never)
            }
        }
    }
}

// A searchable list, because Customer runs to thousands of values.
private struct ValueSearchList: View {
    let options: [FilterOption]
    @Binding var selected: String
    @State private var search = ""
    @Environment(\.dismiss) private var dismiss

    private var matches: [FilterOption] {
        guard !search.trimmingCharacters(in: .whitespaces).isEmpty else { return options }
        return options.filter { $0.label.localizedCaseInsensitiveContains(search) || $0.value.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        List {
            ForEach(matches.prefix(valueMenuCap), id: \.value) { option in
                Button {
                    selected = option.value
                    dismiss()
                } label: {
                    HStack {
                        Text(option.label)
                            .lineLimit(1)
                            .foregroundStyle(.primary)
                        Spacer()
                        if option.value == selected {
                            Image(systemName: "checkmark")
                                .foregroundStyle(.tint)
                        }
                    }
                }
                .accessibilityAddTraits(option.value == selected ? .isSelected : [])
            }
            if matches.count > valueMenuCap {
                Text("Keep typing to narrow \(matches.count.formatted()) matches...")
                    .foregroundStyle(.secondary)
            }
        }
        .overlay {
            if matches.isEmpty { ContentUnavailableView.search(text: search) }
        }
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always))
        .navigationTitle("Value")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ReportAggregateSheet: View {
    let onAdd: (ReportAggregate) -> Void
    @State private var function: AggregateFunction = .count
    @State private var column: ReportColumn = ReportColumn.companion.aggregatable.first ?? .firstResponseMin
    @Environment(\.dismiss) private var dismiss

    private var needsColumn: Bool { function != .count }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Function", selection: $function) {
                    ForEach(AggregateFunction.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                if needsColumn {
                    Picker("Field", selection: $column) {
                        ForEach(ReportColumn.companion.aggregatable, id: \.self) { Text($0.label).tag($0) }
                    }
                }
            }
            .navigationTitle("Add measure")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        onAdd(ReportAggregate(function: function, column: needsColumn ? column : nil))
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

struct ReportColumnsScreen: View {
    let selected: [ReportColumn]
    let onToggle: (ReportColumn) -> Void
    let onSetColumns: ([ReportColumn]) -> Void

    private var allSelected: Bool { selected.count == ReportColumn.allCases.count }

    var body: some View {
        List {
            Section {
                ForEach(ReportColumn.allCases, id: \.self) { column in
                    let isOn = selected.contains(column)
                    Button {
                        onToggle(column)
                    } label: {
                        HStack {
                            Text(column.label)
                                .foregroundStyle(.primary)
                            Spacer()
                            if isOn {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.tint)
                            }
                        }
                    }
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            } header: {
                Text("\(selected.count) of \(ReportColumn.allCases.count) shown")
            }
        }
        .navigationTitle("Columns")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(allSelected ? "Reset" : "Select all") {
                    onSetColumns(allSelected ? ReportConfig.companion.DEFAULT_COLUMNS : ReportColumn.allCases)
                }
            }
        }
    }
}

// Date filter values use the ISO day Kotlin's LocalDate reads.
let isoDay: DateFormatter = {
    let formatter = DateFormatter()
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd"
    return formatter
}()
