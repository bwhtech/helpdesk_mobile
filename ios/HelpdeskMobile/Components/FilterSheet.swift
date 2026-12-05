import SwiftUI
@preconcurrency import Shared

struct FilterSheet<T: AnyObject>: View {
    let fields: [FilterableField<T>]
    let onApply: ([FilterCondition<T>]) -> Void
    var presetLabel: String?
    var onClearPreset: () -> Void = {}

    @Environment(\.dismiss) private var dismiss
    @State private var rows: [EditableCondition<T>]
    @State private var showsPreset: Bool

    init(
        fields: [FilterableField<T>],
        conditions: [FilterCondition<T>],
        onApply: @escaping ([FilterCondition<T>]) -> Void,
        presetLabel: String? = nil,
        onClearPreset: @escaping () -> Void = {}
    ) {
        self.fields = fields
        self.onApply = onApply
        self.presetLabel = presetLabel
        self.onClearPreset = onClearPreset
        _rows = State(initialValue: conditions.map { EditableCondition(condition: $0) })
        _showsPreset = State(initialValue: presetLabel != nil)
    }

    var body: some View {
        NavigationStack {
            Form {
                if showsPreset, let presetLabel {
                    Section {
                        HStack {
                            Text(presetLabel)
                            Spacer()
                            removeButton { showsPreset = false }
                        }
                    }
                }
                if rows.isEmpty && !showsPreset {
                    Section {
                        Text("Empty, add a field to filter by")
                            .foregroundStyle(.secondary)
                    }
                }
                ForEach($rows) { $row in
                    let index = rows.firstIndex { $0.id == row.id } ?? 0
                    Section {
                        ConditionEditor(fields: fields, condition: $row.condition)
                    } header: {
                        HStack {
                            Text(index == 0 && !showsPreset ? "Where" : "And")
                            Spacer()
                            removeButton { rows.removeAll { $0.id == row.id } }
                        }
                    }
                }
                Section {
                    Button("Add filter", systemImage: "plus") {
                        rows.append(EditableCondition(condition: newCondition()))
                    }
                    if !rows.isEmpty || showsPreset {
                        Button("Clear all", role: .destructive) {
                            rows = []
                            showsPreset = false
                        }
                    }
                }
            }
            .navigationTitle("Filters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") {
                        onApply(rows.map(\.condition))
                        if presetLabel != nil && !showsPreset { onClearPreset() }
                        dismiss()
                    }
                }
            }
        }
    }

    private func removeButton(action: @escaping () -> Void) -> some View {
        Button("Remove filter", systemImage: "xmark.circle.fill", action: action)
            .labelStyle(.iconOnly)
            .foregroundStyle(.secondary)
            .buttonStyle(.borderless)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
    }

    private func newCondition() -> FilterCondition<T> {
        let field = fields[0]
        let op = field.defaultOperator
        return FilterCondition(field: field, operator: op, value: defaultValue(field, op))
    }
}

private struct EditableCondition<T: AnyObject>: Identifiable {
    let id = UUID()
    var condition: FilterCondition<T>
}

private struct ConditionEditor<T: AnyObject>: View {
    let fields: [FilterableField<T>]
    @Binding var condition: FilterCondition<T>

    var body: some View {
        Picker("Field", selection: fieldIndex) {
            ForEach(fields.indices, id: \.self) { index in
                Text(fields[index].label).tag(index)
            }
        }
        Picker("Condition", selection: operatorBinding) {
            ForEach(FilterOperator.companion.forType(type: condition.field.type), id: \.self) { op in
                Text(op.label).tag(op)
            }
        }
        ValueEditor(condition: $condition)
    }

    private var fieldIndex: Binding<Int> {
        Binding {
            fields.firstIndex { $0.fieldname == condition.field.fieldname } ?? 0
        } set: { index in
            let field = fields[index]
            let op = field.defaultOperator
            condition = condition.doCopy(field: field, operator: op, value: defaultValue(field, op))
        }
    }

    private var operatorBinding: Binding<FilterOperator> {
        Binding {
            condition.operator
        } set: { op in
            condition = condition.doCopy(field: condition.field, operator: op, value: defaultValue(condition.field, op))
        }
    }
}

private struct ValueEditor<T: AnyObject>: View {
    @Binding var condition: FilterCondition<T>

    var body: some View {
        let field = condition.field
        let op = condition.operator
        if op == .is {
            Picker("Value", selection: value) {
                Text("Set").tag(TicketFilterKt.IS_SET)
                Text("Not Set").tag(TicketFilterKt.IS_NOT_SET)
            }
        } else if field.type == .date && op == .timespan {
            Picker("Value", selection: value) {
                if Timespan.allCases.allSatisfy({ $0.name != condition.value }) {
                    Text("Select").tag(condition.value)
                }
                ForEach(Timespan.allCases, id: \.self) { span in
                    Text(span.label).tag(span.name)
                }
            }
        } else if field.type == .date && op == .between {
            let parts = condition.value.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
            let from = parts.first ?? ""
            let to = parts.count > 1 ? parts[1] : ""
            DateValueRow(label: "From", millis: from) { value.wrappedValue = "\($0),\(to)" }
            DateValueRow(label: "To", millis: to) { value.wrappedValue = "\(from),\($0)" }
        } else if field.type == .date {
            DateValueRow(label: "Date", millis: condition.value) { value.wrappedValue = $0 }
        } else if field.type == .select && (op == .equals || op == .notEquals) {
            Picker("Value", selection: value) {
                if !field.options.contains(condition.value) {
                    Text("Select").tag(condition.value)
                }
                ForEach(field.options, id: \.self) { option in
                    Text(option).tag(option)
                }
            }
        } else {
            TextField(valuePlaceholder(op), text: value)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }
    }

    private var value: Binding<String> {
        Binding {
            condition.value
        } set: { newValue in
            condition = condition.doCopy(field: condition.field, operator: condition.operator, value: newValue)
        }
    }

    private func valuePlaceholder(_ op: FilterOperator) -> String {
        switch op {
        case .in, .notIn: "value 1, value 2"
        case .like, .notLike: "contains..."
        default: "value"
        }
    }
}

// Values are UTC midnight epoch millis of the picked day, as the Android date picker writes them.
private struct DateValueRow: View {
    let label: String
    let millis: String
    let onPick: (String) -> Void

    private static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    var body: some View {
        if let picked = pickedDay {
            DatePicker(label, selection: Binding { picked } set: { onPick(Self.utcMillis(of: $0)) }, displayedComponents: .date)
        } else {
            LabeledContent(label) {
                Button("Select date") { onPick(Self.utcMillis(of: .now)) }
                    .buttonStyle(.borderless)
            }
        }
    }

    private var pickedDay: Date? {
        guard let value = Int64(millis) else { return nil }
        let utcDay = Self.utc.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: TimeInterval(value) / 1000))
        return Calendar(identifier: .gregorian).date(from: utcDay)
    }

    private static func utcMillis(of date: Date) -> String {
        let day = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        let midnight = utc.date(from: day) ?? date
        return String(Int64(midnight.timeIntervalSince1970 * 1000))
    }
}

func defaultValue<T: AnyObject>(_ field: FilterableField<T>, _ op: FilterOperator) -> String {
    TicketFilterEvaluatorKt.defaultValueFor(field: field as Any as! FilterableField<AnyObject>, operator: op)
}

extension Array {
    func matchesAll<T: AnyObject>(_ item: T) -> Bool where Element == FilterCondition<T> {
        TicketFilterEvaluatorKt.matches(map { $0 as Any as! FilterCondition<AnyObject> }, item: item)
    }
}
