import SwiftUI
@preconcurrency import Shared

struct TicketsScreen: View {
    let preset: TicketPreset?
    let onTicketClick: (String) -> Void

    var body: some View {
        List {
            ForEach(["1042", "1041", "1040"], id: \.self) { ticketId in
                Button("Ticket #\(ticketId)") { onTicketClick(ticketId) }
            }
        }
        .navigationTitle(preset?.label ?? BottomNavScreen.tickets.label)
    }
}
