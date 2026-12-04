import SwiftUI
@preconcurrency import Shared

struct DateRangeSheet: View {
    let onConfirm: (Kotlinx_datetimeLocalDate, Kotlinx_datetimeLocalDate) -> Void
    @State private var start: Date
    @State private var end: Date
    @Environment(\.dismiss) private var dismiss

    // Android's picker reaches 59 months back and stops at today.
    private let earliest = Calendar.current.date(byAdding: .month, value: -59, to: Calendar.current.startOfDay(for: .now)) ?? .distantPast

    init(
        initialStart: Kotlinx_datetimeLocalDate?,
        initialEnd: Kotlinx_datetimeLocalDate?,
        onConfirm: @escaping (Kotlinx_datetimeLocalDate, Kotlinx_datetimeLocalDate) -> Void
    ) {
        self.onConfirm = onConfirm
        _start = State(initialValue: initialStart?.date ?? Calendar.current.date(byAdding: .day, value: -7, to: .now) ?? .now)
        _end = State(initialValue: initialEnd?.date ?? .now)
    }

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("From", selection: $start, in: earliest...Date.now, displayedComponents: .date)
                DatePicker("To", selection: $end, in: start...Date.now, displayedComponents: .date)
            }
            .navigationTitle("Custom range")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: start) { _, newStart in
                if end < newStart { end = newStart }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") {
                        onConfirm(.from(start), .from(end))
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
