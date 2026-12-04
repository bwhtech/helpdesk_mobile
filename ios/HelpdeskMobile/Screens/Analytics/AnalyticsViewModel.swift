import Foundation
import Observation
@preconcurrency import Shared

struct ChartData: Identifiable, Equatable, Sendable {
    let label: String
    let value: Int
    var id: String { label }
}

struct DayCount: Identifiable, Equatable, Sendable {
    let day: Date
    let count: Int
    var id: Date { day }
}

enum TimeRange: String, CaseIterable, Identifiable, Sendable {
    case week, month, quarter, all

    var id: String { rawValue }

    var label: String {
        switch self {
        case .week: "Week"
        case .month: "Month"
        case .quarter: "Quarter"
        case .all: "All"
        }
    }
}

struct AnalyticsSnapshot: Sendable {
    let statusDistribution: [ChartData]
    let priorityDistribution: [ChartData]
    let ticketsByDay: [DayCount]
    let totalTickets: Int
    let openPercentage: Double
    let resolvedPercentage: Double
    let responseTimePercentiles: ResponseTimePercentiles
    let slaCompliance: Double
    let thisMonth: PeriodMetrics
}

@Observable
@MainActor
final class AnalyticsViewModel {
    private(set) var isLoading = true
    private(set) var error: String?
    private(set) var selectedTimeRange: TimeRange = .all
    private(set) var snapshot: AnalyticsSnapshot?
    private(set) var activeAgent: Agent?

    private let repository: any TicketRepository
    private let agentRepository: any AgentRepository
    private var allTickets: [Ticket] = []
    private var analyticsTask: Task<Void, Never>?
    private var refreshWaiters: [CheckedContinuation<Void, Never>] = []

    init(repository: any TicketRepository, agentRepository: any AgentRepository) {
        self.repository = repository
        self.agentRepository = agentRepository
    }

    func observe() async {
        for await agent in agentRepository.getActiveAgent() {
            activeAgent = agent
            loadAnalytics(assignedTo: agent?.email)
        }
    }

    // The ticket stream stays open, so pull to refresh waits for its next result, not its end.
    func refresh() async {
        await withCheckedContinuation { continuation in
            refreshWaiters.append(continuation)
            loadAnalytics(assignedTo: activeAgent?.email)
        }
    }

    func setTimeRange(_ range: TimeRange) async {
        selectedTimeRange = range
        snapshot = await Self.compute(allTickets: allTickets, range: range)
    }

    private func loadAnalytics(assignedTo: String?) {
        analyticsTask?.cancel()
        analyticsTask = Task {
            for await result in repository.getTickets(status: nil, priority: nil, assignedTo: assignedTo) {
                switch onEnum(of: result) {
                case .loading:
                    isLoading = snapshot == nil
                case let .success(success):
                    allTickets = success.data as? [Ticket] ?? []
                    snapshot = await Self.compute(allTickets: allTickets, range: selectedTimeRange)
                    isLoading = false
                    error = nil
                    resumeRefreshWaiters()
                case let .error(failure):
                    isLoading = false
                    error = failure.exception.message ?? ""
                    resumeRefreshWaiters()
                }
            }
        }
    }

    private func resumeRefreshWaiters() {
        refreshWaiters.forEach { $0.resume() }
        refreshWaiters = []
    }

    nonisolated private static func compute(allTickets: [Ticket], range: TimeRange) async -> AnalyticsSnapshot {
        let now = Date.now
        let calendar = Calendar.current
        let tickets = filterByRange(allTickets, range: range, now: now, calendar: calendar)
        let kotlinNow = KotlinInstant.from(now)
        let thisMonth = MetricsCalculator.shared.computeMetrics(tickets: allTickets, now: kotlinNow).thisMonth
        let rangeMetrics = MetricsCalculator.shared.computeMetrics(tickets: tickets, now: kotlinNow)
        let total = tickets.count

        return AnalyticsSnapshot(
            statusDistribution: Status.allCases
                .map { status in ChartData(label: status.value, value: tickets.count { $0.status == status }) }
                .filter { $0.value > 0 },
            priorityDistribution: Priority.allCases
                .map { priority in ChartData(label: priority.value, value: tickets.count { $0.priority == priority }) }
                .filter { $0.value > 0 },
            ticketsByDay: Dictionary(grouping: tickets) { calendar.startOfDay(for: $0.createdAt.date) }
                .map { DayCount(day: $0.key, count: $0.value.count) }
                .sorted { $0.day < $1.day },
            totalTickets: total,
            openPercentage: total == 0 ? 0 : Double(tickets.count { $0.isPending() }) / Double(total) * 100,
            resolvedPercentage: total == 0 ? 0 : Double(tickets.count { $0.isResolved() }) / Double(total) * 100,
            responseTimePercentiles: rangeMetrics.responseTimePercentiles,
            slaCompliance: slaCompliance(tickets, now: kotlinNow),
            thisMonth: thisMonth
        )
    }

    nonisolated private static func filterByRange(_ tickets: [Ticket], range: TimeRange, now: Date, calendar: Calendar) -> [Ticket] {
        let today = calendar.startOfDay(for: now)
        let cutoff: Date? = switch range {
        case .week: calendar.date(byAdding: .day, value: -7, to: today)
        case .month: calendar.date(byAdding: .month, value: -1, to: today)
        case .quarter: calendar.date(byAdding: .month, value: -3, to: today)
        case .all: nil
        }
        guard let cutoff else { return tickets }
        return tickets.filter { calendar.startOfDay(for: $0.createdAt.date) >= cutoff }
    }

    nonisolated private static func slaCompliance(_ tickets: [Ticket], now: KotlinInstant) -> Double {
        let judged = tickets.compactMap { ticket -> Bool? in
            switch ticket.agentResolutionSla(now: now) {
            case .met: true
            case .breached: false
            default: nil
            }
        }
        guard !judged.isEmpty else { return 0 }
        return Double(judged.count { $0 }) / Double(judged.count) * 100
    }
}
