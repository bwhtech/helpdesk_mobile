import SwiftUI
@preconcurrency import Shared

struct LeaderboardScreen: View {
    @State private var viewModel: LeaderboardViewModel
    @State private var showsFilterSheet = false
    @State private var showsRangeSheet = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.appColors) private var colors

    init(ticketRepository: any TicketRepository, agentRepository: any AgentRepository, teamRepository: any TeamRepository) {
        _viewModel = State(initialValue: LeaderboardViewModel(
            repository: ticketRepository,
            agentRepository: agentRepository,
            teamRepository: teamRepository
        ))
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(colors.surface)
            .navigationTitle(BottomNavScreen.leaderboard.label)
            .toolbar { toolbar }
            .sheet(isPresented: $showsFilterSheet) {
                FilterSheet(
                    fields: AgentFilterFieldsKt.agentFilterFields(teams: viewModel.teams),
                    conditions: viewModel.conditions,
                    onApply: viewModel.onConditionsChange
                )
            }
            .sheet(isPresented: $showsRangeSheet) {
                DateRangeSheet(initial: viewModel.period as? LeaderboardPeriodCustom) { start, end in
                    viewModel.setPeriod(LeaderboardPeriodCustom(start: start, end: end))
                }
            }
            .task { await viewModel.observe() }
            .task { await viewModel.observeTeams() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { viewModel.refresh() }
            }
    }

    private var showsToolbar: Bool {
        viewModel.hasPermission && viewModel.error == nil && !viewModel.agents.isEmpty
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading && viewModel.agents.isEmpty {
            LeaderboardSkeleton()
        } else if !viewModel.hasPermission {
            ContentUnavailableView(
                "Access restricted",
                systemImage: "lock",
                description: Text("You need Team Lead permissions to view the leaderboard.")
            )
        } else if let error = viewModel.error {
            ContentUnavailableView {
                Label("Couldn't load leaderboard", systemImage: "exclamationmark.circle")
            } description: {
                Text(error)
            } actions: {
                Button("Retry") { Task { await viewModel.forceRefresh() } }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
        } else if viewModel.agents.isEmpty {
            ContentUnavailableView(
                "No agents",
                systemImage: "person.3",
                description: Text("No agent performance data available yet.")
            )
        } else {
            List(viewModel.filteredAgents, id: \.agentEmail) { agent in
                AgentRow(agent: agent)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.base, bottom: Spacing.xs, trailing: Spacing.base))
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .overlay {
                if viewModel.filteredAgents.isEmpty && !viewModel.conditions.isEmpty {
                    ContentUnavailableView(
                        "No agents match",
                        systemImage: "line.3.horizontal.decrease.circle",
                        description: Text("No agents match the current filters.")
                    )
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                // A period with no cached counts refetches; keep the ranking visible while it lands.
                if viewModel.isLoading {
                    ProgressView().progressViewStyle(.linear)
                        .accessibilityLabel("Updating ranking")
                }
            }
            .refreshable { await viewModel.forceRefresh() }
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if showsToolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Menu {
                    Picker("Period", selection: Binding {
                        viewModel.period is LeaderboardPeriodCustom ? nil : viewModel.period.label
                    } set: { label in
                        if let preset = LeaderboardPeriodCompanion.shared.presets.first(where: { $0.label == label }) {
                            viewModel.setPeriod(preset)
                        }
                    }) {
                        ForEach(LeaderboardPeriodCompanion.shared.presets.map(\.label), id: \.self) { label in
                            Text(label).tag(Optional(label))
                        }
                    }
                    Divider()
                    Button {
                        showsRangeSheet = true
                    } label: {
                        if viewModel.period is LeaderboardPeriodCustom {
                            Label("Custom range...", systemImage: "checkmark")
                        } else {
                            Text("Custom range...")
                        }
                    }
                } label: {
                    Label(viewModel.period.chipLabel, systemImage: "calendar")
                        .labelStyle(.titleAndIcon)
                }
                .accessibilityLabel("Period: \(viewModel.period.chipLabel)")
                Button {
                    showsFilterSheet = true
                } label: {
                    Label(
                        viewModel.conditions.isEmpty ? "Filter" : "Filter (\(viewModel.conditions.count))",
                        systemImage: viewModel.conditions.isEmpty
                            ? "line.3.horizontal.decrease.circle"
                            : "line.3.horizontal.decrease.circle.fill"
                    )
                }
            }
        }
    }
}

private extension LeaderboardPeriod {
    // The ISO label of a custom range is too wide for the toolbar.
    var chipLabel: String {
        guard let custom = self as? LeaderboardPeriodCustom else { return label }
        return "\(custom.start.shortLabel) to \(custom.end.shortLabel)"
    }
}

private extension Kotlinx_datetimeLocalDate {
    var date: Date {
        Calendar.current.date(from: DateComponents(year: Int(year), month: Int(month.ordinal) + 1, day: Int(day))) ?? .now
    }

    var shortLabel: String {
        date.formatted(.dateTime.day().month(.abbreviated))
    }

    static func from(_ date: Date) -> Kotlinx_datetimeLocalDate {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return Kotlinx_datetimeLocalDate(year: Int32(parts.year ?? 1970), month: Int32(parts.month ?? 1), day: Int32(parts.day ?? 1))
    }
}

private struct AgentRow: View {
    let agent: AgentPerformance
    @Environment(\.appColors) private var colors

    // Top 3 sit on a tint so they pop above the rest; the current user is always highlighted.
    private var container: Color {
        if agent.isCurrentUser { return colors.primaryContainer }
        return agent.rank <= 3 ? colors.tertiaryContainer : colors.surfaceContainerLow
    }

    private var onContainer: Color {
        if agent.isCurrentUser { return colors.onPrimaryContainer }
        return agent.rank <= 3 ? colors.onTertiaryContainer : colors.onSurface
    }

    var body: some View {
        HStack(spacing: Spacing.md) {
            RankBadge(rank: Int(agent.rank))
            InitialsAvatar(name: agent.agentName, isSelected: agent.isCurrentUser || agent.rank <= 3)
            VStack(alignment: .leading, spacing: 2) {
                Text(agent.agentName)
                    .font(.headline)
                Text("\(agent.ticketsResolved) resolved")
                    .font(.footnote)
                    .opacity(0.75)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 2) {
                Text(agent.averageResponseTime.formatResponseTime())
                    .font(.footnote.weight(.medium))
                Text(agent.averageResolutionTime.formatResolutionTime())
                    .font(.caption)
                    .opacity(0.75)
            }
        }
        .foregroundStyle(onContainer)
        .padding(Spacing.base)
        .background(container, in: RoundedRectangle(cornerRadius: FrappeRadius.lg))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "Rank \(agent.rank), \(agent.agentName)\(agent.isCurrentUser ? ", you" : ""), \(agent.ticketsResolved) resolved, "
                + "average response \(agent.averageResponseTime.formatResponseTime()), "
                + "average resolution \(agent.averageResolutionTime.formatResolutionTime())"
        )
    }
}

private struct RankBadge: View {
    let rank: Int
    @Environment(\.appColors) private var colors

    var body: some View {
        Text(label)
            .font(rank <= 3 ? .title2.weight(.bold) : .headline.weight(.bold))
            .foregroundStyle(rank <= 3 ? colors.onTertiaryContainer : colors.onSurfaceVariant)
            .minimumScaleFactor(0.6)
            .lineLimit(1)
            .frame(width: 40)
    }

    private var label: String {
        switch rank {
        case 1: "🥇"
        case 2: "🥈"
        case 3: "🥉"
        default: "#\(rank)"
        }
    }
}

private struct DateRangeSheet: View {
    let onConfirm: (Kotlinx_datetimeLocalDate, Kotlinx_datetimeLocalDate) -> Void
    @State private var start: Date
    @State private var end: Date
    @Environment(\.dismiss) private var dismiss

    // Android's picker reaches 59 months back and stops at today.
    private let earliest = Calendar.current.date(byAdding: .month, value: -59, to: Calendar.current.startOfDay(for: .now)) ?? .distantPast

    init(initial: LeaderboardPeriodCustom?, onConfirm: @escaping (Kotlinx_datetimeLocalDate, Kotlinx_datetimeLocalDate) -> Void) {
        self.onConfirm = onConfirm
        _start = State(initialValue: initial?.start.date ?? Calendar.current.date(byAdding: .day, value: -7, to: .now) ?? .now)
        _end = State(initialValue: initial?.end.date ?? .now)
    }

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("From", selection: $start, in: earliest...Date.now, displayedComponents: .date)
                DatePicker("To", selection: $end, in: start...Date.now, displayedComponents: .date)
            }
            .navigationTitle("Custom range")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: start) { _, newStart in
                if end < newStart { end = newStart }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") {
                        onConfirm(.from(start), .from(end))
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

private struct LeaderboardSkeleton: View {
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(spacing: Spacing.sm) {
            ForEach(0..<6, id: \.self) { _ in
                RoundedRectangle(cornerRadius: FrappeRadius.lg)
                    .fill(colors.surfaceContainerHigh)
                    .frame(height: 76)
            }
            Spacer()
        }
        .padding(.horizontal, Spacing.base)
        .padding(.top, Spacing.sm)
        .accessibilityElement()
        .accessibilityLabel("Loading leaderboard")
    }
}
