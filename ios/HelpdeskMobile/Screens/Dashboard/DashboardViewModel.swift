import Foundation
import Observation
@preconcurrency import Shared

@Observable
@MainActor
final class DashboardViewModel {
    private(set) var metrics: TicketMetrics?
    private(set) var isLoading = true
    private(set) var error: String?
    private(set) var userName: String?
    private(set) var activeAgent: Agent?

    private let repository: any TicketRepository
    private let agentRepository: any AgentRepository
    private var metricsTask: Task<Void, Never>?

    init(repository: any TicketRepository, agentRepository: any AgentRepository) {
        self.repository = repository
        self.agentRepository = agentRepository
    }

    func observe() async {
        async let user: Void = observeUser()
        async let agent: Void = observeActiveAgent()
        _ = await (user, agent)
    }

    func refresh(force: Bool = false) async {
        if force {
            _ = try? await repository.refresh()
        }
        loadMetrics(assignedTo: activeAgent?.email)
    }

    private func observeActiveAgent() async {
        for await agent in agentRepository.getActiveAgent() {
            activeAgent = agent
            loadMetrics(assignedTo: agent?.email)
        }
    }

    private func observeUser() async {
        for await result in repository.getCurrentUser() {
            if case let .success(success) = onEnum(of: result) {
                userName = success.data?.fullName
            }
        }
    }

    private func loadMetrics(assignedTo: String?) {
        metricsTask?.cancel()
        metricsTask = Task {
            for await result in repository.getTickets(status: nil, priority: nil, assignedTo: assignedTo) {
                switch onEnum(of: result) {
                case .loading:
                    isLoading = metrics == nil
                    error = nil
                case let .success(success):
                    metrics = await Self.computeMetrics(success.data as? [Ticket] ?? [])
                    isLoading = false
                    error = nil
                case let .error(failure):
                    isLoading = false
                    error = failure.exception.message ?? "Failed to load metrics"
                }
            }
        }
    }

    nonisolated private static func computeMetrics(_ tickets: [Ticket]) async -> TicketMetrics {
        let now = KotlinInstant.companion.fromEpochMilliseconds(epochMilliseconds: Int64(Date.now.timeIntervalSince1970 * 1000))
        return MetricsCalculator.shared.computeMetrics(tickets: tickets, now: now)
    }
}
