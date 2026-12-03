import SwiftUI
@preconcurrency import Shared

struct DashboardScreen: View {
    let onOpenPreset: (TicketPreset) -> Void
    @State private var viewModel: DashboardViewModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.appColors) private var colors

    init(ticketRepository: any TicketRepository, agentRepository: any AgentRepository, onOpenPreset: @escaping (TicketPreset) -> Void) {
        self.onOpenPreset = onOpenPreset
        _viewModel = State(initialValue: DashboardViewModel(repository: ticketRepository, agentRepository: agentRepository))
    }

    var body: some View {
        Group {
            if let metrics = viewModel.metrics {
                DashboardContent(
                    metrics: metrics,
                    userName: viewModel.activeAgent?.name ?? viewModel.userName,
                    onOpenPreset: onOpenPreset
                )
                .refreshable { await viewModel.refresh(force: true) }
            } else if let error = viewModel.error {
                ContentUnavailableView {
                    Label("Couldn't load dashboard", systemImage: "exclamationmark.circle")
                } description: {
                    Text(error)
                } actions: {
                    Button("Retry") { Task { await viewModel.refresh(force: true) } }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                }
            } else {
                DashboardSkeleton()
            }
        }
        .background(colors.surface)
        .toolbar(.hidden, for: .navigationBar)
        .task { await viewModel.observe() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await viewModel.refresh() } }
        }
    }
}

private struct DashboardContent: View {
    let metrics: TicketMetrics
    let userName: String?
    let onOpenPreset: (TicketPreset) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                HeroHeader(userName: userName)
                    .overlay(alignment: .topTrailing) {
                        AgentChip()
                            .padding(.horizontal, Spacing.base)
                            .safeAreaPadding(.top)
                    }
                QuickStatsRow(metrics: metrics, onOpenPreset: onOpenPreset)
                SectionTitle("Overview")
                MetricGrid(metrics: metrics)
                SectionTitle("Activity")
                PeriodSummaryCard(title: "This week", period: metrics.thisWeek)
                PeriodSummaryCard(title: "This month", period: metrics.thisMonth)
            }
            .padding(.bottom, Spacing.xl2)
        }
        .ignoresSafeArea(edges: .top)
    }
}

private struct SectionTitle: View {
    let label: String
    @Environment(\.appColors) private var colors

    init(_ label: String) {
        self.label = label
    }

    var body: some View {
        Text(label)
            .font(.headline)
            .foregroundStyle(colors.onSurface)
            .padding(.horizontal, Spacing.base)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct HeroHeader: View {
    let userName: String?
    @Environment(\.appColors) private var colors

    private var firstName: String {
        userName?.split(separator: " ").first.map(String.init) ?? "there"
    }

    private var timeGreeting: String {
        let hour = Calendar.current.component(.hour, from: .now)
        return hour < 12 ? "Good morning" : hour < 17 ? "Good afternoon" : "Good evening"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(timeGreeting)
                .font(.subheadline)
                .foregroundStyle(colors.onSurfaceVariant)
            Text("Hi, \(firstName)")
                .font(.largeTitle.bold())
                .foregroundStyle(colors.onSurface)
            Text("Here's your day at a glance.")
                .font(.body)
                .foregroundStyle(colors.onSurfaceVariant)
                .padding(.top, Spacing.xs)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Spacing.lg)
        .padding(.bottom, Spacing.xl)
        .safeAreaPadding(.top)
        .padding(.top, Spacing.lg)
        .background(tonalGradient(colors.surfaceContainerHigh, colors.primary))
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: heroCornerRadius, bottomTrailingRadius: heroCornerRadius))
    }
}

private struct QuickStat: Identifiable {
    let value: Int32
    let preset: TicketPreset
    let label: String
    let systemImage: String
    let container: Color
    let onContainer: Color
    let accent: Color

    var id: TicketPreset { preset }
}

private struct QuickStatsRow: View {
    let metrics: TicketMetrics
    let onOpenPreset: (TicketPreset) -> Void
    @Environment(\.appColors) private var colors

    private var stats: [QuickStat] {
        let hasOverdue = metrics.overdueCount > 0
        return [
            QuickStat(
                value: metrics.openTicketsCount, preset: .open, label: "Open", systemImage: "tray",
                container: colors.primaryContainer, onContainer: colors.onPrimaryContainer, accent: colors.primary
            ),
            QuickStat(
                value: metrics.today.ticketsResolved, preset: .resolvedToday, label: "Resolved today", systemImage: "timer",
                container: colors.tertiaryContainer, onContainer: colors.onTertiaryContainer, accent: colors.tertiary
            ),
            QuickStat(
                value: metrics.overdueCount, preset: .overdue, label: "Overdue", systemImage: "exclamationmark.triangle",
                container: hasOverdue ? colors.errorContainer : colors.surfaceContainerHigh,
                onContainer: hasOverdue ? colors.onErrorContainer : colors.onSurface,
                accent: hasOverdue ? colors.error : colors.outline
            ),
        ]
    }

    var body: some View {
        HStack(spacing: Spacing.md) {
            ForEach(stats) { stat in
                QuickStatCard(stat: stat) { onOpenPreset(stat.preset) }
            }
        }
        .padding(.horizontal, Spacing.base)
    }
}

private struct QuickStatCard: View {
    let stat: QuickStat
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Image(systemName: stat.systemImage)
                    .font(.title3)
                    .padding(.bottom, Spacing.xs)
                Text(stat.value, format: .number)
                    .font(.title.bold())
                    .contentTransition(.numericText(value: Double(stat.value)))
                    .animation(reduceMotion ? nil : .default, value: stat.value)
                Text(stat.label)
                    .font(.caption.weight(.medium))
                    .opacity(0.8)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(stat.onContainer)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Spacing.base)
            .background(tonalGradient(stat.container, stat.accent))
            .clipShape(RoundedRectangle(cornerRadius: FrappeRadius.xl))
            .contentShape(RoundedRectangle(cornerRadius: FrappeRadius.xl))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(stat.label): \(stat.value)")
        .accessibilityHint("Opens the ticket list")
        .accessibilityAddTraits(.isButton)
    }
}

private struct MetricGrid: View {
    let metrics: TicketMetrics

    var body: some View {
        Grid(horizontalSpacing: Spacing.md, verticalSpacing: Spacing.md) {
            GridRow {
                MetricTile(title: "Avg response", value: metrics.averageResponseTime.formatResponseTime())
                MetricTile(title: "Avg resolution", value: metrics.averageResolutionTime.formatResolutionTime())
            }
            GridRow {
                MetricTile(
                    title: "Urgent open",
                    value: "\(metrics.urgentOpenCount)",
                    isAlert: metrics.urgentOpenCount > 0
                )
                MetricTile(
                    title: "Created this week",
                    value: "\(metrics.thisWeek.ticketsCreated)",
                    trendPercentage: metrics.thisWeek.trendPercentage
                )
            }
        }
        .padding(.horizontal, Spacing.base)
    }
}

private struct MetricTile: View {
    let title: String
    let value: String
    var trendPercentage: Float?
    var isAlert = false
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(colors.onSurfaceVariant)
                .padding(.bottom, Spacing.xs)
            HStack(alignment: .lastTextBaseline, spacing: Spacing.sm) {
                Text(value)
                    .font(.title.bold())
                    .foregroundStyle(isAlert ? colors.error : colors.onSurface)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let trendPercentage {
                    TrendChip(percentage: trendPercentage)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.base)
        .background(colors.surfaceContainerLow, in: RoundedRectangle(cornerRadius: FrappeRadius.xl))
        .accessibilityElement(children: .combine)
    }
}

private struct TrendChip: View {
    let percentage: Float
    @Environment(\.appColors) private var colors

    var body: some View {
        let (systemImage, container, onContainer): (String, Color, Color) =
            if percentage > 0 {
                ("arrow.up.right", colors.tertiaryContainer, colors.onTertiaryContainer)
            } else if percentage < 0 {
                ("arrow.down.right", colors.errorContainer, colors.onErrorContainer)
            } else {
                ("arrow.right", colors.surfaceContainerHigh, colors.onSurface)
            }
        HStack(spacing: 2) {
            Image(systemName: systemImage)
                .font(.caption2.weight(.semibold))
                .imageScale(.small)
            Text(percentage.formatTrendPercentage())
                .font(.caption2.weight(.semibold))
        }
        .foregroundStyle(onContainer)
        .padding(.horizontal, Spacing.sm)
        .padding(.vertical, 2)
        .background(container, in: Capsule())
    }
}

private struct PeriodSummaryCard: View {
    let title: String
    let period: PeriodMetrics
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            HStack {
                Text(title)
                    .font(.title2.bold())
                    .foregroundStyle(colors.onSurface)
                Spacer()
                TrendChip(percentage: period.trendPercentage)
            }
            HStack {
                PeriodStat(value: period.ticketsCreated, label: "Created", accent: colors.primary)
                Spacer()
                PeriodStat(value: period.ticketsResolved, label: "Resolved", accent: colors.tertiary)
                Spacer()
                PeriodStat(value: period.openTickets, label: "Open", accent: colors.onSurface)
            }
        }
        .padding(Spacing.lg)
        .background(colors.surfaceContainer, in: RoundedRectangle(cornerRadius: FrappeRadius.xl2))
        .shadow(color: .black.opacity(0.06), radius: 2, y: 1)
        .padding(.horizontal, Spacing.base)
    }
}

private struct PeriodStat: View {
    let value: Int32
    let label: String
    let accent: Color
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value, format: .number)
                .font(.title.bold())
                .foregroundStyle(accent)
            Text(label)
                .font(.caption.weight(.medium))
                .foregroundStyle(colors.onSurfaceVariant)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value)")
    }
}

private struct DashboardSkeleton: View {
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(spacing: Spacing.md) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                bar(width: 96, height: 14)
                bar(width: 200, height: 28)
                bar(width: 160, height: 14)
            }
            .frame(maxWidth: .infinity, minHeight: 168, alignment: .bottomLeading)
            .padding(Spacing.lg)
            .background(colors.surfaceContainerHigh)
            .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: heroCornerRadius, bottomTrailingRadius: heroCornerRadius))
            HStack(spacing: Spacing.md) {
                ForEach(0..<3, id: \.self) { _ in card }
            }
            .padding(.horizontal, Spacing.base)
            ForEach(0..<2, id: \.self) { _ in
                HStack(spacing: Spacing.md) { card; card }
                    .padding(.horizontal, Spacing.base)
            }
            Spacer()
        }
        .ignoresSafeArea(edges: .top)
        .accessibilityLabel("Loading dashboard")
    }

    private func bar(width: CGFloat, height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: FrappeRadius.sm)
            .fill(colors.onSurface.opacity(0.08))
            .frame(width: width, height: height)
    }

    private var card: some View {
        RoundedRectangle(cornerRadius: FrappeRadius.xl)
            .fill(colors.surfaceContainerHigh)
            .frame(height: 104)
    }
}

private func tonalGradient(_ base: Color, _ accent: Color) -> LinearGradient {
    LinearGradient(colors: [base, base.mix(with: accent, by: 0.25)], startPoint: .topLeading, endPoint: .bottomTrailing)
}

private let heroCornerRadius: CGFloat = 32
