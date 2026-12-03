import Foundation

// Stand-ins for the shared module's TicketPreset and TicketFocus until phase I2.

enum TicketPreset: String, CaseIterable, Sendable, Hashable {
    case open
    case resolvedToday = "resolved_today"
    case overdue

    var slug: String { rawValue }

    var label: String {
        switch self {
        case .open: "Open"
        case .resolvedToday: "Resolved today"
        case .overdue: "Overdue"
        }
    }

    static func fromSlug(_ slug: String?) -> TicketPreset? {
        slug.flatMap(TicketPreset.init(rawValue:))
    }
}

enum TicketFocus: String, Sendable, Hashable {
    case reply, comment

    var slug: String { rawValue }

    static func fromSlug(_ slug: String?) -> TicketFocus? {
        slug.flatMap(TicketFocus.init(rawValue:))
    }
}
