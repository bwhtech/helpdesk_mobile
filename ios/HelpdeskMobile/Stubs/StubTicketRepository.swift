import Foundation
@preconcurrency import Shared

// Canned tickets until the shared module ships repository implementations (S5).
final class StubTicketRepository: NSObject, TicketRepository, @unchecked Sendable {
    func getTickets(status: Status?, priority: Priority?, assignedTo: String?) -> SkieSwiftFlow<Shared.Result<NSArray>> {
        stubFlow(stubLoading(), ResultSuccess(data: StubData.tickets as NSArray))
    }

    func getCurrentUser() -> SkieSwiftFlow<Shared.Result<User>> {
        stubFlow(ResultSuccess(data: StubData.user))
    }

    func getAgentPerformances(period: any LeaderboardPeriod, force: Bool) -> SkieSwiftFlow<Shared.Result<NSArray>> {
        stubFlow(stubLoading(), ResultSuccess(data: StubData.agentPerformances as NSArray))
    }

    func canWrite() -> Bool { true }

    func __refresh() async throws -> Shared.Result<KotlinUnit> {
        try await Task.sleep(for: .milliseconds(600))
        return ResultSuccess(data: KotlinUnit())
    }

    func __clearCache() async throws -> Shared.Result<KotlinUnit> { ResultSuccess(data: KotlinUnit()) }

    func __getTicketById(id: String, force: Bool) async throws -> Shared.Result<Ticket> {
        guard let ticket = StubData.tickets.first(where: { $0.id == id }) else {
            return stubError("Ticket \(id) not found")
        }
        return ResultSuccess(data: ticket)
    }

    func __getConversation(ticketId: String) async throws -> Shared.Result<TicketConversation> {
        try await Task.sleep(for: .milliseconds(400))
        return ResultSuccess(data: StubData.conversation(ticketId: ticketId))
    }

    func __getCachedComments(ticketId: String) async throws -> [Comment] { [] }

    func __sendReply(ticketId: String, message: String) async throws -> Shared.Result<KotlinUnit> { ResultSuccess(data: KotlinUnit()) }

    func __addComment(ticketId: String, content: String) async throws -> Shared.Result<KotlinUnit> { ResultSuccess(data: KotlinUnit()) }

    func __updateTicketStatus(ticketId: String, status: Status) async throws -> Shared.Result<Ticket> {
        try await __getTicketById(id: ticketId, force: false)
    }

    func __updateTicketPriority(ticketId: String, priority: Priority) async throws -> Shared.Result<Ticket> {
        try await __getTicketById(id: ticketId, force: false)
    }
}

// Canned agents until the shared module ships repository implementations (S5).
final class StubAgentRepository: NSObject, AgentRepository, @unchecked Sendable {
    func getAgents() -> SkieSwiftFlow<Shared.Result<NSArray>> {
        stubFlow(ResultSuccess(data: StubData.agents as NSArray))
    }

    func getActiveAgent() -> SkieSwiftOptionalFlow<Agent> {
        stubOptionalFlow(StubData.agents.first)
    }

    func __needsWriteKey(agent: Agent) async throws -> KotlinBoolean { KotlinBoolean(value: false) }

    func __selectLoginUserAsAgent() async throws {}

    func __setActiveAgent(agent: Agent?, provisionWriteKey: Bool) async throws -> Shared.Result<KotlinUnit> {
        ResultSuccess(data: KotlinUnit())
    }
}

// Canned teams until the shared module ships repository implementations (S5).
final class StubTeamRepository: NSObject, TeamRepository, @unchecked Sendable {
    func getTeams() -> SkieSwiftFlow<Shared.Result<NSArray>> {
        stubFlow(ResultSuccess(data: StubData.teams as NSArray))
    }
}
