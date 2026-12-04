import Foundation
@preconcurrency import Shared

enum BottomNavScreen: String, CaseIterable, Identifiable, Hashable {
    case dashboard, tickets, analytics, leaderboard, settings

    var id: String { rawValue }
    var route: String { rawValue }

    var label: String {
        switch self {
        case .dashboard: "Dashboard"
        case .tickets: "Tickets"
        case .analytics: "Analytics"
        case .leaderboard: "Ranking"
        case .settings: "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .dashboard: "square.grid.2x2"
        case .tickets: "list.bullet.rectangle"
        case .analytics: "chart.bar"
        case .leaderboard: "trophy"
        case .settings: "gearshape"
        }
    }
}

enum Screen: Hashable {
    case ticketDetail(ticketId: String, focus: TicketFocus?)
    case reports
    case reportBuilder(templateId: Int64?)
}

enum DeepLink: Equatable {
    case tab(BottomNavScreen)
    case ticket(ticketId: String, focus: TicketFocus?)

    init?(url: URL) {
        guard url.scheme == "helpdesk",
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        else { return nil }
        switch url.host() {
        case "dashboard": self = .tab(.dashboard)
        case "tickets": self = .tab(.tickets)
        case "analytics": self = .tab(.analytics)
        case "ticket":
            let ticketId = url.lastPathComponent
            guard !ticketId.isEmpty, ticketId != "/" else { return nil }
            let focus = components.queryItems?.first { $0.name == "focus" }?.value
            self = .ticket(ticketId: ticketId, focus: TicketFocus.companion.fromSlug(slug: focus))
        default: return nil
        }
    }
}
