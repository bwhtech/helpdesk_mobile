import Foundation
@preconcurrency import Shared

enum StubData {
    static let user = User(email: "priya.nair@example.com", fullName: "Priya Nair", roles: ["Agent"], hasTeamLeadPermission: false)

    static let agents = [
        Agent(email: "priya.nair@example.com", name: "Priya Nair", avatarUrl: nil),
        Agent(email: "daniel.okafor@example.com", name: "Daniel Okafor", avatarUrl: nil),
        Agent(email: "mei.tanaka@example.com", name: "Mei Tanaka", avatarUrl: nil),
    ]

    static let tickets: [Ticket] = [
        ticket("1042", "Invoice PDF shows the wrong tax rate", .open, .urgent, createdHoursAgo: 3, responseDueHours: -1),
        ticket("1041", "Cannot reset password from the login page", .open, .high, createdHoursAgo: 6, responseDueHours: 4),
        ticket("1039", "Northwind Traders: bulk import stuck at 80%", .replied, .medium, createdHoursAgo: 20, respondedHoursAgo: 18),
        ticket("1037", "Delivery Trip report missing driver column", .resolved, .low, createdHoursAgo: 30, respondedHoursAgo: 28, resolvedHoursAgo: 2),
        ticket("1033", "Email notifications arrive twice", .closed, .medium, createdHoursAgo: 90, respondedHoursAgo: 85, resolvedHoursAgo: 40),
        ticket("1030", "Sales Team dashboard loads slowly", .open, .high, createdHoursAgo: 120, responseDueHours: -30),
    ]

    static func instant(hoursAgo hours: Double) -> KotlinInstant {
        KotlinInstant.companion.fromEpochMilliseconds(
            epochMilliseconds: Int64((Date.now.timeIntervalSince1970 - hours * 3600) * 1000)
        )
    }

    private static func ticket(
        _ id: String,
        _ subject: String,
        _ status: Status,
        _ priority: Priority,
        createdHoursAgo: Double,
        respondedHoursAgo: Double? = nil,
        resolvedHoursAgo: Double? = nil,
        responseDueHours: Double? = nil
    ) -> Ticket {
        Ticket(
            id: id,
            subject: subject,
            status: status,
            priority: priority,
            assignedTo: "priya.nair@example.com",
            createdAt: instant(hoursAgo: createdHoursAgo),
            modifiedAt: instant(hoursAgo: resolvedHoursAgo ?? respondedHoursAgo ?? createdHoursAgo),
            firstRespondedAt: respondedHoursAgo.map { instant(hoursAgo: $0) },
            resolvedAt: resolvedHoursAgo.map { instant(hoursAgo: $0) },
            lastAgentResponseAt: respondedHoursAgo.map { instant(hoursAgo: $0) },
            customerName: "Northwind Traders",
            customerId: "northwind",
            assignees: ["priya.nair@example.com"],
            responseBy: responseDueHours.map { instant(hoursAgo: -$0) },
            resolutionBy: nil,
            firstResponseTimeMinutes: respondedHoursAgo.map { KotlinFloat(value: Float((createdHoursAgo - $0) * 60)) },
            avgResponseTimeMinutes: nil,
            resolutionTimeHours: resolvedHoursAgo.map { KotlinFloat(value: Float(createdHoursAgo - $0)) },
            ticketType: "Bug",
            sla: nil,
            agreementStatus: nil,
            description: nil
        )
    }
}
