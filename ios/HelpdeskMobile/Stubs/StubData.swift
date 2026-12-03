import Foundation
@preconcurrency import Shared

enum StubData {
    static let user = User(email: "priya.nair@example.com", fullName: "Priya Nair", roles: ["Agent"], hasTeamLeadPermission: false)

    static let agents = [
        Agent(email: "priya.nair@example.com", name: "Priya Nair", avatarUrl: nil),
        Agent(email: "daniel.okafor@example.com", name: "Daniel Okafor", avatarUrl: nil),
        Agent(email: "mei.tanaka@example.com", name: "Mei Tanaka", avatarUrl: nil),
    ]

    static let teams = [
        Team(name: "Billing", members: ["priya.nair@example.com", "mei.tanaka@example.com"]),
        Team(name: "Product Support", members: ["daniel.okafor@example.com", "arjun.mehta@example.com", "sofia.reyes@example.com"]),
    ]

    static let agentPerformances = [
        AgentPerformance(agentEmail: "mei.tanaka@example.com", agentName: "Mei Tanaka", rank: 1, ticketsResolved: 48, averageResponseTime: 22, averageResolutionTime: 5.5, isCurrentUser: false),
        AgentPerformance(agentEmail: "priya.nair@example.com", agentName: "Priya Nair", rank: 2, ticketsResolved: 41, averageResponseTime: 35, averageResolutionTime: 7.2, isCurrentUser: true),
        AgentPerformance(agentEmail: "daniel.okafor@example.com", agentName: "Daniel Okafor", rank: 3, ticketsResolved: 37, averageResponseTime: 48, averageResolutionTime: 11, isCurrentUser: false),
        AgentPerformance(agentEmail: "arjun.mehta@example.com", agentName: "Arjun Mehta", rank: 4, ticketsResolved: 29, averageResponseTime: 95, averageResolutionTime: 20, isCurrentUser: false),
        AgentPerformance(agentEmail: "sofia.reyes@example.com", agentName: "Sofia Reyes", rank: 5, ticketsResolved: 18, averageResponseTime: 130, averageResolutionTime: 30, isCurrentUser: false),
    ]

    static let tickets: [Ticket] = [
        ticket("1042", "Invoice PDF shows the wrong tax rate", .open, .urgent, createdHoursAgo: 3, responseDueHours: -1),
        ticket(
            "1041", "Cannot reset password from the login page", .open, .high, createdHoursAgo: 6, responseDueHours: 4,
            description: "<p>When I click <b>Forgot password</b> nothing happens.</p><ul><li>Chrome 131</li><li>Safari 18</li></ul>"
        ),
        ticket("1039", "Northwind Traders: bulk import stuck at 80%", .replied, .medium, createdHoursAgo: 20, respondedHoursAgo: 18),
        ticket("1037", "Delivery Trip report missing driver column", .resolved, .low, createdHoursAgo: 30, respondedHoursAgo: 28, resolvedHoursAgo: 2),
        ticket("1033", "Email notifications arrive twice", .closed, .medium, createdHoursAgo: 90, respondedHoursAgo: 85, resolvedHoursAgo: 40),
        ticket("1030", "Sales Team dashboard loads slowly", .open, .high, createdHoursAgo: 120, responseDueHours: -30),
    ]

    static func conversation(ticketId: String) -> TicketConversation {
        guard ticketId == "1042" else { return TicketConversation(comments: [], communications: []) }
        return TicketConversation(
            comments: [
                Comment(
                    name: "c-1042-1",
                    content: "<p>The Maharashtra tax template was saved at <b>18%</b> instead of 12%. Fixing it now.</p>",
                    commentedBy: "Daniel Okafor",
                    createdAt: instant(hoursAgo: 1.5),
                    attachments: []
                ),
            ],
            communications: [
                Communication(
                    name: "m-1042-1",
                    content: "<p>Hello,</p><p>Our invoice <b>SINV-0912</b> shows 18% GST where it should be 12%. Screenshot attached.</p><p>Anita Rao<br>Northwind Traders</p>",
                    sender: "Anita Rao",
                    sentByAgent: false,
                    createdAt: instant(hoursAgo: 3),
                    subject: "Invoice PDF shows the wrong tax rate",
                    attachments: [
                        Attachment(name: "f-1042-1", url: "https://example.com/files/sinv-0912.png", fileName: "sinv-0912.png", isImage: true),
                        Attachment(name: "f-1042-2", url: "https://example.com/files/sinv-0912.pdf", fileName: "sinv-0912.pdf", isImage: false),
                    ]
                ),
                Communication(
                    name: "m-1042-2",
                    content: "<p>Hi Anita, thanks for the screenshot. We're checking the tax template and will update you within the hour. See <a href=\"https://example.com/kb/gst\">our GST guide</a> meanwhile.</p>",
                    sender: "Priya Nair",
                    sentByAgent: true,
                    createdAt: instant(hoursAgo: 2),
                    subject: "Re: Invoice PDF shows the wrong tax rate",
                    attachments: []
                ),
            ]
        )
    }

    static let summaryLabels = ["Open", "Replied", "Paused", "Resolved"]

    static let reportTemplates = [
        ReportTemplate(
            id: 2,
            name: "Weekly backlog by agent",
            config: ReportConfig(
                columns: ReportConfig.companion.DEFAULT_COLUMNS,
                filters: [ReportFilter(column: .status, operator: .equals, value: "Open")],
                groupBy: .agent,
                sortBy: .created,
                sortDirection: .desc,
                dateRange: .last7,
                mode: .summary,
                aggregates: ReportConfig.companion.DEFAULT_AGGREGATES,
                chartType: .bar,
                customStart: nil,
                customEnd: nil
            ),
            updatedAt: instant(hoursAgo: 26)
        ),
        ReportTemplate(id: 1, name: "Billing escalations", config: nil, updatedAt: instant(hoursAgo: 24 * 9)),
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
        responseDueHours: Double? = nil,
        description: String? = nil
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
            description: description
        )
    }
}
