import Foundation
import Observation
@preconcurrency import Shared

struct TicketDetailMessage: Equatable {
    let id = UUID()
    let text: String
}

@Observable
@MainActor
final class TicketDetailViewModel {
    private(set) var ticket: Ticket?
    private(set) var isLoading = true
    private(set) var error: String?
    private(set) var comments: [Comment] = []
    private(set) var isLoadingComments = false
    private(set) var communications: [Communication] = []
    private(set) var isLoadingCommunications = false
    private(set) var communicationsError: String?
    private(set) var isUpdating = false
    private(set) var isAddingComment = false
    private(set) var isSendingReply = false
    private(set) var activeAgent: Agent?
    private(set) var canWrite = false
    var showsSelectAgentPrompt = false
    var message: TicketDetailMessage?

    private let ticketId: String
    private let repository: any TicketRepository
    private let agentRepository: any AgentRepository

    init(ticketId: String, repository: any TicketRepository, agentRepository: any AgentRepository) {
        self.ticketId = ticketId
        self.repository = repository
        self.agentRepository = agentRepository
    }

    func observe() async {
        for await agent in agentRepository.getActiveAgent() {
            activeAgent = agent
            canWrite = repository.canWrite()
        }
    }

    func loadTicket() async {
        isLoading = true
        error = nil
        guard let result = try? await repository.getTicketById(id: ticketId, force: false) else { return }
        switch onEnum(of: result) {
        case let .success(success):
            ticket = success.data
            isLoading = false
            await loadConversation()
        case let .error(failure):
            isLoading = false
            error = failure.exception.message ?? "Failed to load ticket"
        case .loading:
            break
        }
    }

    private func loadConversation() async {
        let cachedComments = (try? await repository.getCachedComments(ticketId: ticketId)) ?? []
        comments = cachedComments
        isLoadingComments = cachedComments.isEmpty
        isLoadingCommunications = communications.isEmpty
        communicationsError = nil
        guard let result = try? await repository.getConversation(ticketId: ticketId) else { return }
        switch onEnum(of: result) {
        case let .success(success):
            comments = success.data?.comments ?? []
            communications = success.data?.communications ?? []
            isLoadingComments = false
            isLoadingCommunications = false
        case let .error(failure):
            isLoadingComments = false
            isLoadingCommunications = false
            communicationsError = failure.exception.message ?? "Couldn't load replies"
        case .loading:
            break
        }
    }

    func sendReply(_ text: String) async {
        await runWrite(
            busy: \.isSendingReply,
            successMessage: "Reply sent",
            failureMessage: "Failed to send reply",
            write: { try await self.repository.sendReply(ticketId: self.ticketId, message: text) }
        ) { (_: KotlinUnit?) in
            await self.loadConversation()
            // reply_via_agent moves the ticket to "Replied", so refresh quietly
            if let fresh = try? await self.repository.getTicketById(id: self.ticketId, force: true),
               case let .success(success) = onEnum(of: fresh) {
                self.ticket = success.data
            }
        }
    }

    func updateStatus(_ status: Status) async {
        await runWrite(
            busy: \.isUpdating,
            successMessage: "Status updated to \(status.value)",
            failureMessage: "Failed to update status",
            write: { try await self.repository.updateTicketStatus(ticketId: self.ticketId, status: status) }
        ) { (ticket: Ticket?) in
            if let ticket { self.ticket = ticket }
        }
    }

    func updatePriority(_ priority: Priority) async {
        await runWrite(
            busy: \.isUpdating,
            successMessage: "Priority updated to \(priority.value)",
            failureMessage: "Failed to update priority",
            write: { try await self.repository.updateTicketPriority(ticketId: self.ticketId, priority: priority) }
        ) { (ticket: Ticket?) in
            if let ticket { self.ticket = ticket }
        }
    }

    func addComment(_ content: String) async {
        await runWrite(
            busy: \.isAddingComment,
            successMessage: "Comment added",
            failureMessage: "Failed to add comment",
            write: { try await self.repository.addComment(ticketId: self.ticketId, content: content) }
        ) { (_: KotlinUnit?) in
            await self.loadConversation()
        }
    }

    // Writes must be attributed to a chosen agent; block and prompt if none is active.
    private func runWrite<T: AnyObject>(
        busy: ReferenceWritableKeyPath<TicketDetailViewModel, Bool>,
        successMessage: String,
        failureMessage: String,
        write: () async throws -> Shared.Result<T>,
        onSuccess: (T?) async -> Void
    ) async {
        guard activeAgent != nil else {
            showsSelectAgentPrompt = true
            return
        }
        self[keyPath: busy] = true
        let result = try? await write()
        self[keyPath: busy] = false
        guard let result else { return }
        switch onEnum(of: result) {
        case let .success(success):
            message = TicketDetailMessage(text: successMessage)
            await onSuccess(success.data)
        case .error:
            message = TicketDetailMessage(text: failureMessage)
        case .loading:
            break
        }
    }
}
