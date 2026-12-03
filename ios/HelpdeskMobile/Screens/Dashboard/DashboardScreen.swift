import SwiftUI
@preconcurrency import Shared

struct DashboardScreen: View {
    let onOpenPreset: (TicketPreset) -> Void

    var body: some View {
        List {
            Section("Tickets") {
                ForEach(TicketPreset.allCases, id: \.self) { preset in
                    Button(preset.label) { onOpenPreset(preset) }
                }
            }
        }
        .navigationTitle(BottomNavScreen.dashboard.label)
    }
}
