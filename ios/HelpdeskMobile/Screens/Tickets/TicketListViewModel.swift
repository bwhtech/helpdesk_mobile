import Foundation
import Observation
@preconcurrency import Shared

enum SortOption: String, CaseIterable, Identifiable {
    case newest, oldest, priorityHigh, priorityLow, slaUrgent

    var id: String { rawValue }

    var label: String {
        switch self {
        case .newest: "Newest First"
        case .oldest: "Oldest First"
        case .priorityHigh: "Priority: High to Low"
        case .priorityLow: "Priority: Low to High"
        case .slaUrgent: "SLA Urgency"
        }
    }
}

enum TicketListEvent: Equatable {
    case statusChanged(ticketId: String, previous: Status)
    case bulkStatusChanged(updated: Int, selected: Int)
}

@Observable
@MainActor
final class TicketListViewModel {
    private(set) var tickets: [Ticket] = []
    private(set) var filteredTickets: [Ticket] = []
    private(set) var isLoading = true
    private(set) var error: String?
    private(set) var conditions: [FilterCondition<Ticket>] = []
    private(set) var sortOption: SortOption = .newest
    private(set) var preset: TicketPreset?
    private(set) var activeAgent: Agent?
    private(set) var canWrite = false
    var selectedTicketIds: Set<String> = []
    var event: TicketListEvent?
    var searchQuery = ""

    private let repository: any TicketRepository
    private let agentRepository: any AgentRepository
    private var ticketsTask: Task<Void, Never>?

    init(repository: any TicketRepository, agentRepository: any AgentRepository) {
        self.repository = repository
        self.agentRepository = agentRepository
    }

    var statusFilter: Status? {
        conditions.first { $0.field.fieldname == TicketFilterFields.shared.STATUS.fieldname && $0.operator == .equals }
            .flatMap { condition in Status.allCases.first { $0.value == condition.value } }
    }

    var filterCount: Int { conditions.count + (preset == nil ? 0 : 1) }

    func observe() async {
        for await agent in agentRepository.getActiveAgent() {
            activeAgent = agent
            canWrite = repository.canWrite()
            loadTickets(assignedTo: agent?.email)
        }
    }

    func onSearchQueryChange() async {
        try? await Task.sleep(for: .milliseconds(300))
        guard !Task.isCancelled else { return }
        applyFilters()
    }

    func onStatusFilterChange(_ status: Status?) {
        setQuickEquals(TicketFilterFields.shared.STATUS, value: status?.value)
    }

    func onConditionsChange(_ conditions: [FilterCondition<Ticket>]) {
        self.conditions = conditions
        applyFilters()
    }

    func onPresetChange(_ preset: TicketPreset?) {
        self.preset = preset
        applyFilters()
    }

    // Android opens a fresh list per dashboard handoff; the iOS tab keeps its list, so start over here.
    func openWithPreset(_ preset: TicketPreset) {
        conditions = []
        searchQuery = ""
        self.preset = nil
        if preset == .open { onStatusFilterChange(.open) } else { onPresetChange(preset) }
    }

    func onSortOptionChange(_ option: SortOption) {
        sortOption = option
        applyFilters()
    }

    func nextStatus(after status: Status) -> Status {
        switch status {
        case .open: .replied
        case .replied, .awaitingApproval: .resolved
        case .resolved, .closed: .open
        }
    }

    func cycleStatus(_ ticket: Ticket) async {
        guard canWrite else { return }
        let previous = ticket.status
        if await updateStatus(ticketId: ticket.id, to: nextStatus(after: previous)) {
            event = .statusChanged(ticketId: ticket.id, previous: previous)
        }
    }

    func undoStatus(ticketId: String, previous: Status) async {
        _ = await updateStatus(ticketId: ticketId, to: previous)
    }

    func bulkSetStatus(_ status: Status) async {
        let ids = Array(selectedTicketIds)
        guard !ids.isEmpty else { return }
        var updated = 0
        for id in ids where await updateStatus(ticketId: id, to: status) {
            updated += 1
        }
        event = .bulkStatusChanged(updated: updated, selected: ids.count)
        selectedTicketIds = []
    }

    func refresh() async {
        _ = try? await repository.refresh()
        loadTickets(assignedTo: activeAgent?.email)
    }

    private func setQuickEquals(_ field: FilterableField<Ticket>, value: String?) {
        var next = conditions.filter { !($0.field.fieldname == field.fieldname && $0.operator == .equals) }
        if let value {
            next.append(FilterCondition(field: field, operator: .equals, value: value))
        }
        conditions = next
        applyFilters()
    }

    private func updateStatus(ticketId: String, to status: Status) async -> Bool {
        guard let result = try? await repository.updateTicketStatus(ticketId: ticketId, status: status),
              case let .success(success) = onEnum(of: result),
              let ticket = success.data
        else { return false }
        tickets = tickets.map { $0.id == ticket.id ? ticket : $0 }
        applyFilters()
        return true
    }

    private func loadTickets(assignedTo: String?) {
        ticketsTask?.cancel()
        ticketsTask = Task {
            for await result in repository.getTickets(status: nil, priority: nil, assignedTo: assignedTo) {
                switch onEnum(of: result) {
                case .loading:
                    isLoading = tickets.isEmpty
                case let .success(success):
                    tickets = success.data as? [Ticket] ?? []
                    isLoading = false
                    error = nil
                    applyFilters()
                case let .error(failure):
                    isLoading = false
                    error = failure.exception.message ?? "Failed to load tickets"
                }
            }
        }
    }

    private func applyFilters() {
        let now = KotlinInstant.from(.now)
        var filtered = tickets

        if let preset {
            let zone = Kotlinx_datetimeTimeZone.companion.currentSystemDefault()
            filtered = filtered.filter { preset.matches(ticket: $0, now: now, zone: zone) }
        }
        if !conditions.isEmpty {
            filtered = filtered.filter { conditions.matchesAll($0) }
        }
        let query = searchQuery.trimmingCharacters(in: .whitespaces)
        if !query.isEmpty {
            filtered = filtered.filter {
                $0.subject.localizedCaseInsensitiveContains(query) || $0.id.localizedCaseInsensitiveContains(query)
            }
        }

        filteredTickets = switch sortOption {
        case .newest: filtered.sorted { $0.createdAt.compareTo(other: $1.createdAt) > 0 }
        case .oldest: filtered.sorted { $0.createdAt.compareTo(other: $1.createdAt) < 0 }
        case .priorityHigh: filtered.sorted { $0.priority.weight > $1.priority.weight }
        case .priorityLow: filtered.sorted { $0.priority.weight < $1.priority.weight }
        case .slaUrgent: filtered.sorted { lhs, rhs in
            let lhsOverdue = lhs.isOverdue(currentTime: now), rhsOverdue = rhs.isOverdue(currentTime: now)
            if lhsOverdue != rhsOverdue { return lhsOverdue }
            return (lhs.responseBy?.toEpochMilliseconds() ?? .max) < (rhs.responseBy?.toEpochMilliseconds() ?? .max)
        }
        }
    }
}
