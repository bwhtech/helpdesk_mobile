import SwiftUI
@preconcurrency import Shared

struct TicketsScreen: View {
    let presetRequest: PresetRequest?

    @State private var viewModel: TicketListViewModel
    @State private var showsFilterSheet = false
    @State private var editMode: EditMode = .inactive
    @Environment(\.appColors) private var colors
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        ticketRepository: any TicketRepository,
        agentRepository: any AgentRepository,
        presetRequest: PresetRequest?
    ) {
        self.presetRequest = presetRequest
        _viewModel = State(initialValue: TicketListViewModel(repository: ticketRepository, agentRepository: agentRepository))
    }

    var body: some View {
        @Bindable var viewModel = viewModel
        content
            .background(colors.surface)
            .navigationTitle(BottomNavScreen.tickets.label)
            .searchable(text: $viewModel.searchQuery, prompt: "Search tickets")
            .toolbar { toolbar }
            .environment(\.editMode, $editMode)
            .sheet(isPresented: $showsFilterSheet) {
                FilterSheet(
                    fields: TicketFilterFields.shared.ALL,
                    conditions: viewModel.conditions,
                    onApply: viewModel.onConditionsChange,
                    presetLabel: viewModel.preset?.label,
                    onClearPreset: { viewModel.onPresetChange(nil) }
                )
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: Spacing.sm) {
                    if let event = viewModel.event {
                        FeedbackToast(event: event) { previous, ticketId in
                            Task { await viewModel.undoStatus(ticketId: ticketId, previous: previous) }
                        } onTimeout: {
                            viewModel.event = nil
                        }
                    }
                    if editMode.isEditing {
                        SelectionBar(count: viewModel.selectedTicketIds.count) {
                            Task {
                                await viewModel.bulkSetStatus(.resolved)
                                editMode = .inactive
                            }
                        }
                    }
                }
                .animation(reduceMotion ? nil : .default, value: viewModel.event)
                .animation(reduceMotion ? nil : .default, value: editMode.isEditing)
            }
            .task { await viewModel.observe() }
            .task(id: viewModel.searchQuery) { await viewModel.onSearchQueryChange() }
            .onChange(of: presetRequest, initial: true) { _, request in
                if let request { viewModel.openWithPreset(request.preset) }
            }
            .onChange(of: editMode.isEditing) { _, editing in
                if !editing { viewModel.selectedTicketIds = [] }
            }
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading {
            TicketsSkeleton()
        } else if let error = viewModel.error, viewModel.tickets.isEmpty {
            ContentUnavailableView {
                Label("Couldn't load tickets", systemImage: "exclamationmark.circle")
            } description: {
                Text(error)
            } actions: {
                Button("Retry") { Task { await viewModel.refresh() } }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
        } else {
            TicketList(viewModel: viewModel, isEditing: editMode.isEditing)
            .safeAreaInset(edge: .top, spacing: 0) {
                StatusChipsRow(
                    statusFilter: viewModel.statusFilter,
                    presetLabel: viewModel.preset?.label,
                    onStatusFilterChange: viewModel.onStatusFilterChange,
                    onClearPreset: { viewModel.onPresetChange(nil) }
                )
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            if viewModel.canWrite && !viewModel.filteredTickets.isEmpty {
                Button(editMode.isEditing ? "Done" : "Select") {
                    editMode = editMode.isEditing ? .inactive : .active
                }
            }
            Menu {
                Picker("Sort", selection: Binding { viewModel.sortOption } set: { viewModel.onSortOptionChange($0) }) {
                    ForEach(SortOption.allCases) { option in
                        Text(option.label).tag(option)
                    }
                }
            } label: {
                Label("Sort: \(viewModel.sortOption.label)", systemImage: "arrow.up.arrow.down")
            }
            Button {
                showsFilterSheet = true
            } label: {
                Label(
                    viewModel.filterCount == 0 ? "Filter" : "Filter (\(viewModel.filterCount))",
                    systemImage: viewModel.filterCount == 0
                        ? "line.3.horizontal.decrease.circle"
                        : "line.3.horizontal.decrease.circle.fill"
                )
            }
        }
    }
}

struct PresetRequest: Equatable {
    let id = UUID()
    let preset: TicketPreset
}

private struct TicketList: View {
    let viewModel: TicketListViewModel
    let isEditing: Bool
    @Environment(\.appColors) private var colors

    var body: some View {
        @Bindable var viewModel = viewModel
        TimelineView(.everyMinute) { context in
            List(selection: $viewModel.selectedTicketIds) {
                ForEach(viewModel.filteredTickets, id: \.id) { ticket in
                    let next = viewModel.nextStatus(after: ticket.status)
                    NavigationLink(value: Screen.ticketDetail(ticketId: ticket.id, focus: nil)) {
                        TicketRow(
                            ticket: ticket,
                            now: context.date,
                            canCycleStatus: viewModel.canWrite && !isEditing,
                            nextStatus: next
                        ) {
                            Task { await viewModel.cycleStatus(ticket) }
                        }
                    }
                    .tag(ticket.id)
                    .listRowBackground(colors.surface)
                    .swipeActions(edge: .leading, allowsFullSwipe: true) {
                        if viewModel.canWrite && !isEditing {
                            Button("Mark \(next.value)", systemImage: next.systemImage) {
                                Task { await viewModel.cycleStatus(ticket) }
                            }
                            .tint(colors.tertiary)
                        }
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .overlay {
                if viewModel.filteredTickets.isEmpty {
                    ContentUnavailableView(
                        "No tickets",
                        systemImage: "tray",
                        description: Text("Adjust filters or try a different search.")
                    )
                }
            }
            .refreshable { await viewModel.refresh() }
        }
    }
}

private struct TicketRow: View {
    let ticket: Ticket
    let now: Date
    let canCycleStatus: Bool
    let nextStatus: Status
    let onStatusCycle: () -> Void
    @Environment(\.appColors) private var colors

    private var isOverdue: Bool { ticket.isOverdue(currentTime: .from(now)) }

    private var isApproachingSla: Bool {
        guard !isOverdue, ticket.isPending(), let responseBy = ticket.responseBy else { return false }
        let hoursLeft = Int(responseBy.date.timeIntervalSince(now) / 3600)
        return (0...2).contains(hoursLeft)
    }

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.md) {
            Circle()
                .fill(isOverdue ? colors.error : isApproachingSla ? colors.tertiary : .clear)
                .frame(width: 8, height: 8)
                .padding(.top, 6)
            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack(spacing: Spacing.sm) {
                    Text(ticket.id)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(colors.onSurfaceVariant)
                    if isOverdue {
                        TonalPill(label: "Overdue", container: colors.errorContainer, onContainer: colors.onErrorContainer)
                    } else if isApproachingSla {
                        TonalPill(label: "SLA soon", container: colors.tertiaryContainer, onContainer: colors.onTertiaryContainer)
                    }
                }
                Text(ticket.subject)
                    .font(.headline)
                    .foregroundStyle(colors.onSurface)
                    .lineLimit(2)
                HStack(spacing: Spacing.sm) {
                    Button(action: onStatusCycle) {
                        StatusPill(status: ticket.status)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .disabled(!canCycleStatus)
                    .accessibilityLabel("Status \(ticket.status.value)")
                    .accessibilityHint(canCycleStatus ? "Changes status to \(nextStatus.value)" : "")
                    PriorityPill(priority: ticket.priority)
                    Spacer(minLength: 0)
                    Text(ticket.modifiedAt.toRelativeTime(now: now))
                        .font(.caption)
                        .foregroundStyle(colors.onSurfaceVariant)
                }
            }
        }
        .padding(.vertical, Spacing.xs)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
    }

    private var accessibilityLabel: String {
        var label = "\(ticket.id), \(ticket.subject), status \(ticket.status.value), priority \(ticket.priority.value), updated \(ticket.modifiedAt.toRelativeTime(now: now))"
        if isOverdue {
            label += ", overdue"
        } else if isApproachingSla {
            label += ", SLA approaching"
        }
        return label
    }
}

private struct StatusChipsRow: View {
    let statusFilter: Status?
    let presetLabel: String?
    let onStatusFilterChange: (Status?) -> Void
    let onClearPreset: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.sm) {
                if let presetLabel {
                    Button(action: onClearPreset) {
                        Label(presetLabel, systemImage: "xmark")
                            .labelStyle(TrailingIconLabelStyle())
                    }
                    .buttonStyle(ChipButtonStyle(selected: true, container: colors.primaryContainer, onContainer: colors.onPrimaryContainer))
                    .accessibilityHint("Removes the dashboard filter")
                }
                Button("All") { onStatusFilterChange(nil) }
                    .buttonStyle(ChipButtonStyle(selected: statusFilter == nil, container: colors.secondaryContainer, onContainer: colors.onSecondaryContainer))
                ForEach(Status.allCases, id: \.self) { status in
                    Button(status.value) {
                        onStatusFilterChange(statusFilter == status ? nil : status)
                    }
                    .buttonStyle(ChipButtonStyle(
                        selected: statusFilter == status,
                        container: status.containerColor(colors),
                        onContainer: status.onContainerColor(colors)
                    ))
                }
            }
            .padding(.horizontal, Spacing.base)
            .padding(.vertical, Spacing.xs)
        }
        .background(colors.surface)
    }
}

private struct ChipButtonStyle: ButtonStyle {
    let selected: Bool
    let container: Color
    let onContainer: Color
    @Environment(\.appColors) private var colors

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.medium))
            .foregroundStyle(selected ? onContainer : colors.onSurface)
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, 6)
            .background(selected ? container : colors.surfaceContainerLow, in: Capsule())
            .overlay(Capsule().strokeBorder(colors.accentOutline, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .frame(minHeight: 44)
            .contentShape(Capsule())
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct TrailingIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Spacing.xs) {
            configuration.title
            configuration.icon.imageScale(.small)
        }
    }
}

private struct SelectionBar: View {
    let count: Int
    let onResolveAll: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        HStack {
            Text("\(count) selected")
                .font(.headline)
            Spacer()
            Button("Resolve all", action: onResolveAll)
                .buttonStyle(.borderedProminent)
                .disabled(count == 0)
        }
        .padding(.horizontal, Spacing.base)
        .padding(.vertical, Spacing.sm)
        .frame(minHeight: 44)
        .background(.bar)
    }
}

private struct FeedbackToast: View {
    let event: TicketListEvent
    let onUndo: (Status, String) -> Void
    let onTimeout: () -> Void
    @Environment(\.appColors) private var colors
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack {
            Text(message)
                .font(.subheadline)
            Spacer()
            if case let .statusChanged(ticketId, previous) = event {
                Button("Undo") {
                    onUndo(previous, ticketId)
                    onTimeout()
                }
                .font(.subheadline.weight(.semibold))
                .frame(minWidth: 44, minHeight: 44)
            }
        }
        .padding(.horizontal, Spacing.base)
        .padding(.vertical, Spacing.xs)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: FrappeRadius.md))
        .padding(.horizontal, Spacing.base)
        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
        .task(id: event) {
            AccessibilityNotification.Announcement(message).post()
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { onTimeout() }
        }
    }

    private var message: String {
        switch event {
        case .statusChanged: "Status updated"
        case let .bulkStatusChanged(updated, selected): "Status updated on \(updated) of \(selected) tickets"
        }
    }
}

private struct TicketsSkeleton: View {
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(spacing: Spacing.sm) {
            ForEach(0..<6, id: \.self) { _ in
                RoundedRectangle(cornerRadius: FrappeRadius.lg)
                    .fill(colors.surfaceContainerHigh)
                    .frame(height: 96)
            }
            Spacer()
        }
        .padding(.horizontal, Spacing.base)
        .padding(.top, Spacing.sm)
        .accessibilityElement()
        .accessibilityLabel("Loading tickets")
    }
}
