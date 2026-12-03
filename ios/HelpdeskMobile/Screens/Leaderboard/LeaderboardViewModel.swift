import Foundation
import Observation
@preconcurrency import Shared

@Observable
@MainActor
final class LeaderboardViewModel {
    private(set) var agents: [AgentPerformance] = []
    private(set) var filteredAgents: [AgentPerformance] = []
    private(set) var isLoading = true
    private(set) var error: String?
    private(set) var hasPermission = true
    private(set) var activeAgent: Agent?
    private(set) var teams: [Team] = []
    private(set) var conditions: [FilterCondition<AgentPerformance>] = []
    private(set) var period: any LeaderboardPeriod = LeaderboardPeriodAllTime.shared

    private let repository: any TicketRepository
    private let agentRepository: any AgentRepository
    private let teamRepository: any TeamRepository
    private var leaderboardTask: Task<Void, Never>?
    private var refreshWaiters: [CheckedContinuation<Void, Never>] = []

    init(repository: any TicketRepository, agentRepository: any AgentRepository, teamRepository: any TeamRepository) {
        self.repository = repository
        self.agentRepository = agentRepository
        self.teamRepository = teamRepository
    }

    func observe() async {
        for await agent in agentRepository.getActiveAgent() {
            activeAgent = agent
            checkPermissionAndLoad()
        }
    }

    func refresh() {
        checkPermissionAndLoad()
    }

    // The ranking stream stays open, so pull to refresh waits for its next result, not its end.
    func forceRefresh() async {
        await withCheckedContinuation { continuation in
            refreshWaiters.append(continuation)
            checkPermissionAndLoad(force: true)
        }
    }

    func setPeriod(_ period: any LeaderboardPeriod) {
        guard !(period as AnyObject).isEqual(self.period) else { return }
        self.period = period
        isLoading = true
        checkPermissionAndLoad()
    }

    func onConditionsChange(_ conditions: [FilterCondition<AgentPerformance>]) {
        self.conditions = conditions
        applyFilters()
    }

    func observeTeams() async {
        for await result in teamRepository.getTeams() {
            if case let .success(success) = onEnum(of: result) {
                teams = success.data as? [Team] ?? []
            }
        }
    }

    private func checkPermissionAndLoad(force: Bool = false) {
        leaderboardTask?.cancel()
        leaderboardTask = Task {
            for await result in repository.getCurrentUser() {
                switch onEnum(of: result) {
                case let .success(success):
                    hasPermission = success.data?.canViewLeaderboard() ?? false
                    if hasPermission {
                        await loadAgents(force: force)
                    } else {
                        isLoading = false
                        resumeRefreshWaiters()
                    }
                case let .error(failure):
                    isLoading = false
                    error = failure.exception.message ?? ""
                    resumeRefreshWaiters()
                case .loading:
                    break
                }
            }
        }
    }

    private func loadAgents(force: Bool) async {
        for await result in repository.getAgentPerformances(period: period, force: force) {
            switch onEnum(of: result) {
            case .loading:
                isLoading = true
            case let .success(success):
                agents = success.data as? [AgentPerformance] ?? []
                isLoading = false
                error = nil
                applyFilters()
                resumeRefreshWaiters()
            case let .error(failure):
                isLoading = false
                error = failure.exception.message ?? ""
                resumeRefreshWaiters()
            }
        }
    }

    private func applyFilters() {
        filteredAgents = conditions.isEmpty
            ? agents
            : agents.filter { conditions.matchesAll($0) }.enumerated().map { index, performance in
                performance.doCopy(
                    agentEmail: performance.agentEmail,
                    agentName: performance.agentName,
                    rank: Int32(index + 1),
                    ticketsResolved: performance.ticketsResolved,
                    averageResponseTime: performance.averageResponseTime,
                    averageResolutionTime: performance.averageResolutionTime,
                    isCurrentUser: performance.isCurrentUser
                )
            }
    }

    private func resumeRefreshWaiters() {
        refreshWaiters.forEach { $0.resume() }
        refreshWaiters = []
    }
}
