import SwiftUI
@preconcurrency import Shared

struct TicketDetailScreen: View {
    let ticketId: String
    let focus: TicketFocus?

    @State private var viewModel: TicketDetailViewModel
    @State private var hapticTrigger = 0
    @Environment(\.appColors) private var colors
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(ticketId: String, focus: TicketFocus?, ticketRepository: any TicketRepository, agentRepository: any AgentRepository) {
        self.ticketId = ticketId
        self.focus = focus
        _viewModel = State(initialValue: TicketDetailViewModel(
            ticketId: ticketId,
            repository: ticketRepository,
            agentRepository: agentRepository
        ))
    }

    var body: some View {
        @Bindable var viewModel = viewModel
        content
            .background(colors.surface)
            .navigationTitle(ticketId)
            .navigationBarTitleDisplayMode(.inline)
            .alert("Select an agent first", isPresented: $viewModel.showsSelectAgentPrompt) {
                Button("Got it", role: .cancel) {}
            } message: {
                Text("Changes are recorded as the selected agent. Pick an active agent in Settings → Active agent before replying or editing this ticket.")
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let message = viewModel.message {
                    Toast(message: message.text, trigger: message) { viewModel.message = nil }
                        .padding(.bottom, Spacing.sm)
                }
            }
            .animation(reduceMotion ? nil : .default, value: viewModel.message)
            .sensoryFeedback(.impact(weight: .medium), trigger: hapticTrigger)
            .task { await viewModel.observe() }
            .task { if viewModel.ticket == nil { await viewModel.loadTicket() } }
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading {
            TicketDetailSkeleton()
        } else if let error = viewModel.error {
            ContentUnavailableView {
                Label("Couldn't load ticket", systemImage: "exclamationmark.circle")
            } description: {
                Text(error)
            } actions: {
                Button("Retry") { Task { await viewModel.loadTicket() } }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
        } else if let ticket = viewModel.ticket {
            TicketDetailContent(ticket: ticket, focus: focus, viewModel: viewModel) { write in
                hapticTrigger += 1
                Task { await write(viewModel) }
            }
        }
    }
}

private enum ConversationTab: Hashable {
    case replies, comments
}

private struct TicketDetailContent: View {
    let ticket: Ticket
    let focus: TicketFocus?
    let viewModel: TicketDetailViewModel
    let perform: (@escaping (TicketDetailViewModel) async -> Void) -> Void

    @State private var activeTab: ConversationTab
    @State private var highlightedId: String?
    @Environment(\.appColors) private var colors
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        ticket: Ticket,
        focus: TicketFocus?,
        viewModel: TicketDetailViewModel,
        perform: @escaping (@escaping (TicketDetailViewModel) async -> Void) -> Void
    ) {
        self.ticket = ticket
        self.focus = focus
        self.viewModel = viewModel
        self.perform = perform
        _activeTab = State(initialValue: focus == .comment ? .comments : .replies)
    }

    // A notification points at one item, so land on it rather than the top of the ticket.
    private var focusedItems: [(id: String, createdAt: KotlinInstant)] {
        focus == .comment
            ? viewModel.comments.map { ($0.name, $0.createdAt) }
            : viewModel.communications.map { ($0.name, $0.createdAt) }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.base) {
                    header
                    if viewModel.communications.isEmpty && !viewModel.isLoadingCommunications,
                       let description = ticket.description_, htmlHasContent(description) {
                        SectionCard(title: "Description") {
                            HtmlText(html: description)
                                .font(.body)
                                .foregroundStyle(colors.onSurface)
                        }
                    }
                    detailsCard
                    timelineCard
                    slaCard
                    conversation
                }
                .padding(.horizontal, Spacing.base)
                .padding(.vertical, Spacing.sm)
            }
            .scrollDismissesKeyboard(.interactively)
            .task(id: focusedItems.count) {
                guard focus != nil, let newest = focusedItems.max(by: { $0.createdAt.compareTo(other: $1.createdAt) < 0 }) else { return }
                highlightedId = newest.id
                withAnimation(reduceMotion ? nil : .default) { proxy.scrollTo(newest.id, anchor: .bottom) }
                try? await Task.sleep(for: .milliseconds(2500))
                highlightedId = nil
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                Divider().overlay(colors.outlineVariant)
                if viewModel.canWrite {
                    TicketComposer(
                        isSendingReply: viewModel.isSendingReply,
                        isAddingComment: viewModel.isAddingComment,
                        onSendReply: { text in perform { await $0.sendReply(text) } },
                        onAddComment: { text in perform { await $0.addComment(text) } }
                    )
                } else {
                    Text("Read-only: replies and comments need an agent with API access")
                        .font(.footnote)
                        .foregroundStyle(colors.onSurfaceVariant)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(Spacing.md)
                }
            }
            .background(colors.surface)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(ticket.subject)
                .font(.title2.weight(.semibold))
                .foregroundStyle(colors.onSurface)
            HStack(spacing: Spacing.sm) {
                PillPicker(
                    title: "Status",
                    current: ticket.status,
                    options: Status.allCases,
                    label: \.value,
                    isUpdating: viewModel.isUpdating,
                    pill: { StatusPill(status: $0) }
                ) { status in perform { await $0.updateStatus(status) } }
                PillPicker(
                    title: "Priority",
                    current: ticket.priority,
                    options: Priority.allCases.reversed(),
                    label: \.value,
                    isUpdating: viewModel.isUpdating,
                    pill: { PriorityPill(priority: $0) }
                ) { priority in perform { await $0.updatePriority(priority) } }
                if ticket.isOverdue(currentTime: .from(.now)) {
                    TonalPill(label: "Overdue", container: colors.errorContainer, onContainer: colors.onErrorContainer)
                }
            }
        }
    }

    private var detailsCard: some View {
        SectionCard(title: "Details") {
            DetailRow(label: "Ticket ID", value: ticket.id)
            if let type = ticket.ticketType { DetailRow(label: "Type", value: type) }
            if let sla = ticket.sla { DetailRow(label: "SLA", value: sla) }
            if let customer = ticket.customerName { DetailRow(label: "Customer", value: customer) }
            if let assignedTo = ticket.assignedTo { DetailRow(label: "Assigned to", value: assignedTo) }
            if ticket.assignees.count > 1 {
                DetailRow(label: "All assignees", value: ticket.assignees.joined(separator: ", "))
            }
        }
    }

    private var timelineCard: some View {
        SectionCard(title: "Timeline") {
            DetailRow(label: "Created", value: ticket.createdAt.formatTimestamp())
            DetailRow(label: "Last modified", value: ticket.modifiedAt.toRelativeTime())
            if let at = ticket.firstRespondedAt { DetailRow(label: "First response", value: at.formatTimestamp()) }
            if let at = ticket.resolvedAt { DetailRow(label: "Resolved", value: at.formatTimestamp()) }
        }
    }

    @ViewBuilder
    private var slaCard: some View {
        if ticket.responseBy != nil || ticket.resolutionBy != nil
            || ticket.firstResponseTimeMinutes != nil || ticket.resolutionTimeHours != nil {
            SectionCard(title: "SLA & performance") {
                if let at = ticket.responseBy { DetailRow(label: "Response due", value: at.formatTimestamp()) }
                if let at = ticket.resolutionBy { DetailRow(label: "Resolution due", value: at.formatTimestamp()) }
                if let at = ticket.lastAgentResponseAt { DetailRow(label: "Last agent reply", value: at.formatTimestamp()) }
                if ticket.resolutionBy != nil {
                    DetailRow(label: "Resolution SLA", value: ticket.agentResolutionSla(now: .from(.now)).label)
                }
                if let minutes = ticket.firstResponseTimeMinutes {
                    DetailRow(label: "First response time", value: minutes.floatValue.formatResponseTime())
                }
                if let minutes = ticket.avgResponseTimeMinutes {
                    DetailRow(label: "Avg response time", value: minutes.floatValue.formatResponseTime())
                }
                if let hours = ticket.resolutionTimeHours {
                    DetailRow(label: "Resolution time", value: hours.floatValue.formatResolutionTime())
                }
            }
        }
    }

    private var conversation: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Picker("Conversation", selection: $activeTab) {
                Text("Replies (\(viewModel.communications.count))").tag(ConversationTab.replies)
                Text("Comments (\(viewModel.comments.count))").tag(ConversationTab.comments)
            }
            .pickerStyle(.segmented)
            .frame(minHeight: 44)

            switch activeTab {
            case .replies:
                if viewModel.isLoadingCommunications && viewModel.communications.isEmpty {
                    ProgressView().frame(maxWidth: .infinity).padding(Spacing.lg)
                } else if let error = viewModel.communicationsError, viewModel.communications.isEmpty {
                    Text("Couldn't load replies: \(error)")
                        .foregroundStyle(colors.error)
                        .padding(Spacing.md)
                } else if viewModel.communications.isEmpty {
                    Text("No emails yet. Use Reply below to email the customer.")
                        .foregroundStyle(colors.onSurfaceVariant)
                        .padding(Spacing.md)
                } else {
                    ForEach(viewModel.communications, id: \.name) { communication in
                        CommunicationBubble(
                            communication: communication,
                            highlighted: focus == .reply && communication.name == highlightedId
                        )
                        .id(communication.name)
                    }
                }
            case .comments:
                if viewModel.isLoadingComments && viewModel.comments.isEmpty {
                    ProgressView().frame(maxWidth: .infinity).padding(Spacing.lg)
                } else if viewModel.comments.isEmpty {
                    Text("No comments yet. Be the first to comment.")
                        .foregroundStyle(colors.onSurfaceVariant)
                        .padding(Spacing.md)
                } else {
                    ForEach(viewModel.comments, id: \.name) { comment in
                        CommentBubble(comment: comment, highlighted: focus == .comment && comment.name == highlightedId)
                            .id(comment.name)
                    }
                }
            }
        }
    }
}

private struct SectionCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(colors.onSurfaceVariant)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 0) { content }
        }
        .padding(Spacing.base)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(colors.surfaceContainerLow, in: RoundedRectangle(cornerRadius: FrappeRadius.lg))
    }
}

private struct DetailRow: View {
    let label: String
    let value: String
    @Environment(\.appColors) private var colors
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.sm))
        layout {
            Text(label)
                .foregroundStyle(colors.onSurfaceVariant)
                .containerRelativeFrame(.horizontal, alignment: .leading) { width, _ in
                    dynamicTypeSize.isAccessibilitySize ? width : width * 0.35
                }
            Text(value)
                .foregroundStyle(colors.onSurface)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
        }
        .font(.subheadline)
        .padding(.vertical, Spacing.xs)
        .accessibilityElement(children: .combine)
    }
}

private struct PillPicker<Option: Hashable, Pill: View>: View {
    let title: String
    let current: Option
    let options: [Option]
    let label: KeyPath<Option, String>
    let isUpdating: Bool
    @ViewBuilder let pill: (Option) -> Pill
    let onChange: (Option) -> Void

    var body: some View {
        Menu {
            Picker(title, selection: Binding { current } set: { if $0 != current { onChange($0) } }) {
                ForEach(options, id: \.self) { option in
                    Text(option[keyPath: label]).tag(option)
                }
            }
        } label: {
            HStack(spacing: 2) {
                pill(current)
                Image(systemName: "chevron.up.chevron.down")
                    .imageScale(.small)
                    .font(.caption)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .disabled(isUpdating)
        .accessibilityLabel("\(title) \(current[keyPath: label])")
        .accessibilityHint("Changes the \(title.lowercased())")
    }
}

private struct CommentBubble: View {
    let comment: Comment
    let highlighted: Bool
    @Environment(\.appColors) private var colors

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            InitialsAvatar(name: comment.commentedBy, size: 32)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(comment.commentedBy)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(colors.onSurface)
                    Spacer()
                    Text(comment.createdAt.toRelativeTime())
                        .font(.caption2)
                        .foregroundStyle(colors.onSurfaceVariant)
                }
                .accessibilityElement(children: .combine)
                HtmlText(html: comment.content)
                    .font(.subheadline)
                    .foregroundStyle(colors.onSurface)
                AttachmentStrip(attachments: comment.attachments)
            }
            .padding(Spacing.md)
            .background(colors.surfaceContainerLow, in: RoundedRectangle(cornerRadius: FrappeRadius.lg))
            .highlightBorder(highlighted)
        }
    }
}

private struct CommunicationBubble: View {
    let communication: Communication
    let highlighted: Bool
    @Environment(\.appColors) private var colors

    var body: some View {
        // Agent replies sit on a tinted surface to set them apart from inbound mail.
        let sentByAgent = communication.sentByAgent
        let onContainer = sentByAgent ? colors.onPrimaryContainer : colors.onSurface
        HStack(alignment: .top, spacing: Spacing.sm) {
            InitialsAvatar(name: communication.sender, size: 32)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: Spacing.sm) {
                    Text(communication.sender)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    TonalPill(
                        label: sentByAgent ? "Agent" : "Customer",
                        container: sentByAgent ? colors.primary : colors.surfaceContainerHighest,
                        onContainer: sentByAgent ? colors.onPrimary : colors.onSurfaceVariant
                    )
                    Spacer(minLength: Spacing.sm)
                    Text(communication.createdAt.toRelativeTime())
                        .font(.caption2)
                        .foregroundStyle(sentByAgent ? colors.onPrimaryContainer : colors.onSurfaceVariant)
                }
                .accessibilityElement(children: .combine)
                HtmlText(html: communication.content)
                    .font(.subheadline)
                AttachmentStrip(attachments: communication.attachments)
            }
            .foregroundStyle(onContainer)
            .padding(Spacing.md)
            .background(sentByAgent ? colors.primaryContainer : colors.surfaceContainerLow, in: RoundedRectangle(cornerRadius: FrappeRadius.lg))
            .highlightBorder(highlighted)
        }
    }
}

private struct AttachmentStrip: View {
    let attachments: [Attachment]
    @State private var fullScreenImage: Attachment?
    @Environment(\.appColors) private var colors
    @Environment(\.openURL) private var openURL

    var body: some View {
        if !attachments.isEmpty {
            VStack(spacing: Spacing.xs) {
                ForEach(attachments, id: \.name) { attachment in
                    Button {
                        if attachment.isImage {
                            fullScreenImage = attachment
                        } else if let url = URL(string: attachment.url) {
                            openURL(url)
                        }
                    } label: {
                        AttachmentCard(attachment: attachment)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(attachment.fileName)
                    .accessibilityHint(attachment.isImage ? "View image" : "Open attachment")
                }
            }
            .padding(.top, Spacing.sm)
            .fullScreenCover(item: Binding(
                get: { fullScreenImage.map(IdentifiedAttachment.init) },
                set: { fullScreenImage = $0?.attachment }
            )) { item in
                FullScreenImage(attachment: item.attachment)
            }
        }
    }
}

private struct IdentifiedAttachment: Identifiable {
    let attachment: Attachment
    var id: String { attachment.name }
}

private struct AttachmentCard: View {
    let attachment: Attachment
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(spacing: 0) {
            if attachment.isImage {
                AsyncImage(url: URL(string: attachment.url)) { image in
                    image.resizable().scaledToFit()
                } placeholder: {
                    Image(systemName: "photo").foregroundStyle(colors.onSurfaceVariant)
                }
                .frame(maxWidth: .infinity, minHeight: 96, maxHeight: 240)
                .background(colors.surfaceContainer)
            }
            HStack(spacing: Spacing.sm) {
                Image(systemName: attachment.isImage ? "photo" : "paperclip")
                Text(attachment.fileName)
                    .foregroundStyle(colors.onSurface)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: attachment.isImage ? "eye" : "arrow.up.right.square")
            }
            .font(.subheadline)
            .foregroundStyle(colors.onSurfaceVariant)
            .padding(Spacing.sm)
            .frame(minHeight: 44)
        }
        .clipShape(RoundedRectangle(cornerRadius: FrappeRadius.md))
        .overlay(RoundedRectangle(cornerRadius: FrappeRadius.md).strokeBorder(colors.outlineVariant))
        .contentShape(RoundedRectangle(cornerRadius: FrappeRadius.md))
    }
}

private struct FullScreenImage: View {
    let attachment: Attachment
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            AsyncImage(url: URL(string: attachment.url)) { image in
                image.resizable().scaledToFit()
            } placeholder: {
                ProgressView().tint(.white)
            }
            .padding(Spacing.base)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.black.opacity(0.94))
            .accessibilityLabel(attachment.fileName)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .toolbarBackground(.black, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
    }
}

private struct ReplyTemplate: Identifiable {
    let label: String
    let body: String
    var id: String { label }
}

private let replyTemplates = [
    ReplyTemplate(label: "Looking into this", body: "Hi, thanks for reaching out. I'm looking into this and will get back to you shortly."),
    ReplyTemplate(label: "Need info", body: "Could you share a bit more detail: steps to reproduce, screenshots, or the exact error message?"),
    ReplyTemplate(label: "Resolved", body: "This should be resolved now. Please confirm on your end and let me know if anything else is off."),
    ReplyTemplate(label: "Escalating", body: "I've escalated this to the right team. You'll hear back from them shortly."),
]

private struct TicketComposer: View {
    let isSendingReply: Bool
    let isAddingComment: Bool
    let onSendReply: (String) -> Void
    let onAddComment: (String) -> Void

    @State private var isOpen = false
    @State private var isReply = true
    @State private var text = ""
    @Environment(\.appColors) private var colors

    private var isSending: Bool { isReply ? isSendingReply : isAddingComment }
    private var trimmedText: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        if isOpen {
            form
        } else {
            HStack(spacing: Spacing.sm) {
                Button { isReply = true; isOpen = true } label: {
                    Text("Reply").frame(maxWidth: .infinity, minHeight: 30)
                }
                .buttonStyle(.borderedProminent)
                Button { isReply = false; isOpen = true } label: {
                    Text("Comment").frame(maxWidth: .infinity, minHeight: 30)
                }
                .buttonStyle(.bordered)
            }
            .buttonBorderShape(.capsule)
            .padding(.horizontal, Spacing.base)
            .padding(.vertical, Spacing.sm)
        }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(spacing: Spacing.sm) {
                Picker("Message type", selection: $isReply) {
                    Text("Reply").tag(true)
                    Text("Comment").tag(false)
                }
                .pickerStyle(.segmented)
                Button { isOpen = false } label: {
                    Image(systemName: "xmark").frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityLabel("Close")
            }

            if isReply {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Spacing.sm) {
                        ForEach(replyTemplates) { template in
                            Button(template.label) { text = template.body }
                                .font(.subheadline)
                                .foregroundStyle(colors.onSurface)
                                .padding(.horizontal, Spacing.md)
                                .padding(.vertical, 6)
                                .background(colors.surfaceContainerLow, in: Capsule())
                                .overlay(Capsule().strokeBorder(colors.accentOutline))
                                .frame(minHeight: 44)
                                .contentShape(Capsule())
                                .accessibilityHint("Fills in a reply template")
                        }
                    }
                }
            }

            TextField(isReply ? "Reply to the customer..." : "Add an internal comment...", text: $text, axis: .vertical)
                .lineLimit(1...4)
                .padding(Spacing.md)
                .frame(minHeight: 44)
                .background(colors.surfaceContainerLow, in: RoundedRectangle(cornerRadius: FrappeRadius.lg))
                .overlay(RoundedRectangle(cornerRadius: FrappeRadius.lg).strokeBorder(colors.outlineVariant))
                .disabled(isSending)

            HStack(spacing: Spacing.sm) {
                Text(isReply ? "Emails the customer and marks the ticket replied." : "Internal note, the customer won't see this.")
                    .font(.caption)
                    .foregroundStyle(colors.onSurfaceVariant)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    let body = trimmedText
                    guard !body.isEmpty else { return }
                    if isReply { onSendReply(body) } else { onAddComment(body) }
                    text = ""
                    isOpen = false
                } label: {
                    HStack(spacing: Spacing.xs) {
                        if isSending { ProgressView().controlSize(.small) }
                        Text(isReply ? "Send" : "Post")
                        Image(systemName: "paperplane")
                    }
                    .frame(minHeight: 30)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .disabled(isSending || trimmedText.isEmpty)
            }
        }
        .padding(.horizontal, Spacing.base)
        .padding(.vertical, Spacing.sm)
    }
}

private struct TicketDetailSkeleton: View {
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            block(width: 80, height: 14)
            block(width: 260, height: 26)
            HStack(spacing: Spacing.sm) {
                block(width: 64, height: 22)
                block(width: 64, height: 22)
            }
            block(width: nil, height: 32)
                .padding(.vertical, Spacing.sm)
            ForEach(0..<2, id: \.self) { _ in
                block(width: nil, height: 96)
            }
            Spacer()
        }
        .padding(Spacing.base)
        .accessibilityElement()
        .accessibilityLabel("Loading ticket")
    }

    private func block(width: CGFloat?, height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: FrappeRadius.sm)
            .fill(colors.surfaceContainerHigh)
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
    }
}

private extension View {
    // Marks the item a notification pointed at while the highlight lasts.
    func highlightBorder(_ highlighted: Bool) -> some View {
        modifier(HighlightBorder(highlighted: highlighted))
    }
}

private struct HighlightBorder: ViewModifier {
    let highlighted: Bool
    @Environment(\.appColors) private var colors

    func body(content: Content) -> some View {
        content.overlay {
            if highlighted {
                RoundedRectangle(cornerRadius: FrappeRadius.lg).strokeBorder(colors.primary, lineWidth: 2)
            }
        }
    }
}

private extension KotlinInstant {
    func formatTimestamp() -> String {
        date.formatted(.dateTime.day().month(.abbreviated).year().hour().minute())
    }
}
