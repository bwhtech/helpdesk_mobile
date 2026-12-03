import SwiftUI
@preconcurrency import Shared

struct TicketDetailScreen: View {
    let ticketId: String
    let focus: TicketFocus?

    var body: some View {
        ContentUnavailableView("Ticket #\(ticketId)", systemImage: "text.bubble")
            .navigationTitle("#\(ticketId)")
            .navigationBarTitleDisplayMode(.inline)
    }
}
