import Charts
import SwiftUI
@preconcurrency import Shared

struct AnalyticsScreen: View {
    @State private var viewModel: AnalyticsViewModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.appColors) private var colors

    init(ticketRepository: any TicketRepository, agentRepository: any AgentRepository) {
        _viewModel = State(initialValue: AnalyticsViewModel(repository: ticketRepository, agentRepository: agentRepository))
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(colors.surface)
            .navigationTitle(BottomNavScreen.analytics.label)
            .task { await viewModel.observe() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await viewModel.refresh() } }
            }
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading {
            AnalyticsSkeleton()
        } else if let error = viewModel.error {
            ContentUnavailableView {
                Label("Couldn't load analytics", systemImage: "exclamationmark.circle")
            } description: {
                Text(error)
            } actions: {
                Button("Retry") { Task { await viewModel.refresh() } }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
        } else if let snapshot = viewModel.snapshot {
            ScrollView {
                LazyVStack(spacing: Spacing.md) {
                    Picker("Time range", selection: Binding {
                        viewModel.selectedTimeRange
                    } set: { range in
                        Task { await viewModel.setTimeRange(range) }
                    }) {
                        ForEach(TimeRange.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .frame(minHeight: 44)

                    AnalyticsCard {
                        HStack {
                            SummaryStat(value: "\(snapshot.totalTickets)", label: "Total", color: colors.onSurface)
                            SummaryStat(value: snapshot.openPercentage.percentText, label: "Open", color: colors.error)
                            SummaryStat(value: snapshot.resolvedPercentage.percentText, label: "Resolved", color: colors.primary)
                        }
                    }
                    if !snapshot.statusDistribution.isEmpty {
                        AnalyticsCard(title: "Status distribution") { StatusDonut(data: snapshot.statusDistribution) }
                    }
                    if !snapshot.priorityDistribution.isEmpty {
                        AnalyticsCard(title: "Priority distribution") { PriorityBars(data: snapshot.priorityDistribution) }
                    }
                    if snapshot.ticketsByDay.count >= 2 {
                        AnalyticsCard(title: "Tickets over time") { TicketsOverTime(data: snapshot.ticketsByDay) }
                    }
                    AnalyticsCard(title: "Response time percentiles") {
                        PercentileRow(label: "P50 (median)", minutes: snapshot.responseTimePercentiles.p50)
                        PercentileRow(label: "P90", minutes: snapshot.responseTimePercentiles.p90)
                        PercentileRow(label: "P95", minutes: snapshot.responseTimePercentiles.p95)
                    }
                    AnalyticsCard(title: "SLA compliance", alignment: .center) {
                        SlaDial(percentage: snapshot.slaCompliance)
                    }
                    AnalyticsCard(title: "This month") {
                        HStack {
                            SummaryStat(value: "\(snapshot.thisMonth.ticketsCreated)", label: "Created", color: colors.tertiary)
                            SummaryStat(value: "\(snapshot.thisMonth.ticketsResolved)", label: "Resolved", color: colors.primary)
                            SummaryStat(value: "\(snapshot.thisMonth.openTickets)", label: "Open", color: colors.error)
                        }
                    }
                }
                .padding(.horizontal, Spacing.base)
                .padding(.top, Spacing.sm)
                .padding(.bottom, Spacing.lg)
            }
            .refreshable { await viewModel.refresh() }
        }
    }
}

private extension Double {
    var percentText: String { String(format: "%.0f%%", self) }
}

private struct AnalyticsCard<Content: View>: View {
    var title: String?
    var alignment: HorizontalAlignment = .leading
    @ViewBuilder let content: Content
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(alignment: alignment, spacing: Spacing.md) {
            if let title {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(colors.onSurface)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(alignment: alignment, spacing: 0) { content }
                .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
        }
        .padding(Spacing.base)
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
        .background(colors.surfaceContainerLow, in: RoundedRectangle(cornerRadius: FrappeRadius.lg))
    }
}

private struct SummaryStat: View {
    let value: String
    let label: String
    let color: Color
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.title.weight(.bold))
                .foregroundStyle(color)
            Text(label)
                .font(.caption.weight(.medium))
                .foregroundStyle(colors.onSurfaceVariant)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

private struct PercentileRow: View {
    let label: String
    let minutes: Float
    @Environment(\.appColors) private var colors

    var body: some View {
        HStack {
            Text(label).foregroundStyle(colors.onSurfaceVariant)
            Spacer()
            Text(minutes.formatResponseTime())
                .fontWeight(.semibold)
                .foregroundStyle(colors.onSurface)
        }
        .font(.subheadline)
        .padding(.vertical, Spacing.xs)
        .accessibilityElement(children: .combine)
    }
}

// Colours come from the colour roles so charts follow the active accent.
private func chartPalette(_ colors: AppColors) -> [Color] {
    [colors.primary, colors.tertiary, colors.secondary, colors.error, colors.primaryContainer, colors.tertiaryContainer]
}

private struct StatusDonut: View {
    let data: [ChartData]
    @Environment(\.appColors) private var colors

    var body: some View {
        let palette = chartPalette(colors)
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.md) { donut(palette); legend(palette) }
            VStack(alignment: .leading, spacing: Spacing.md) { donut(palette); legend(palette) }
        }
    }

    private func donut(_ palette: [Color]) -> some View {
        Chart(Array(data.enumerated()), id: \.element.id) { index, item in
            SectorMark(angle: .value("Tickets", item.value), innerRadius: .ratio(0.57), angularInset: 1)
                .foregroundStyle(palette[index % palette.count])
                .accessibilityLabel(item.label)
                .accessibilityValue("\(item.value) tickets")
        }
        .chartLegend(.hidden)
        .frame(width: 140, height: 140)
    }

    private func legend(_ palette: [Color]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            ForEach(Array(data.enumerated()), id: \.element.id) { index, item in
                HStack(spacing: Spacing.sm) {
                    Circle().fill(palette[index % palette.count]).frame(width: 10, height: 10)
                    Text("\(item.label) (\(item.value))")
                        .font(.footnote)
                        .foregroundStyle(colors.onSurface)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

private struct PriorityBars: View {
    let data: [ChartData]
    @Environment(\.appColors) private var colors

    var body: some View {
        let palette = chartPalette(colors)
        Chart(Array(data.enumerated()), id: \.element.id) { index, item in
            BarMark(x: .value("Tickets", item.value), y: .value("Priority", item.label), height: .fixed(24))
                .foregroundStyle(palette[index % palette.count])
                .clipShape(RoundedRectangle(cornerRadius: FrappeRadius.sm))
                .annotation(position: .trailing) {
                    Text("\(item.value)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(colors.onSurface)
                }
        }
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks { _ in AxisValueLabel().font(.footnote).foregroundStyle(colors.onSurfaceVariant) }
        }
        .frame(height: CGFloat(data.count) * 36)
    }
}

private struct TicketsOverTime: View {
    let data: [DayCount]
    @Environment(\.appColors) private var colors

    var body: some View {
        Chart(data) { item in
            AreaMark(x: .value("Day", item.day, unit: .day), y: .value("Tickets", item.count))
                .foregroundStyle(colors.primary.opacity(0.10))
            LineMark(x: .value("Day", item.day, unit: .day), y: .value("Tickets", item.count))
                .foregroundStyle(colors.primary)
                .symbol(.circle)
        }
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [2, 4])).foregroundStyle(colors.outlineVariant)
                AxisValueLabel().foregroundStyle(colors.onSurfaceVariant)
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 5)) { _ in
                AxisValueLabel(format: .dateTime.day().month(.defaultDigits)).foregroundStyle(colors.onSurfaceVariant)
            }
        }
        .frame(height: 200)
    }
}

private struct SlaDial: View {
    let percentage: Double
    @Environment(\.appColors) private var colors

    // Threshold colour reads "good" vs "warning" at a glance, without text.
    private var progressColor: Color {
        switch percentage {
        case 90...: colors.primary
        case 75...: colors.tertiary
        default: colors.error
        }
    }

    var body: some View {
        ZStack {
            Circle().stroke(colors.surfaceContainerHigh, lineWidth: 10)
            Circle()
                .trim(from: 0, to: min(max(percentage / 100, 0), 1))
                .stroke(progressColor, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(percentage.percentText)
                .font(.title.weight(.bold))
                .foregroundStyle(colors.onSurface)
        }
        .frame(width: 140, height: 140)
        .accessibilityElement()
        .accessibilityLabel("SLA compliance")
        .accessibilityValue(percentage.percentText)
    }
}

private struct AnalyticsSkeleton: View {
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(spacing: Spacing.md) {
            ForEach(0..<4, id: \.self) { _ in
                RoundedRectangle(cornerRadius: FrappeRadius.lg)
                    .fill(colors.surfaceContainerHigh)
                    .frame(height: 120)
            }
            Spacer()
        }
        .padding(Spacing.base)
        .accessibilityElement()
        .accessibilityLabel("Loading analytics")
    }
}
