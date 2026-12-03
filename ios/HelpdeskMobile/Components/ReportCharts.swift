import Charts
import SwiftUI
@preconcurrency import Shared

// Charts stay readable up to this many slices; the rest fold into "Other".
private let maxSlices = 8

private extension AppColors {
    var chartColors: [Color] {
        [primary, tertiary, secondary, primaryContainer, tertiaryContainer, secondaryContainer, accentOutline, outline]
    }
}

private struct ChartSlice: Identifiable {
    let id: Int
    let label: String
    let value: Double
}

struct ReportBarChart: View {
    let points: [ChartPoint]
    @Environment(\.appColors) private var colors

    private var slices: [ChartSlice] {
        points.prefix(maxSlices).enumerated().map { ChartSlice(id: $0.offset, label: $0.element.label, value: $0.element.value) }
    }

    var body: some View {
        Chart(slices) { slice in
            BarMark(x: .value("Value", slice.value), y: .value("Group", slice.label))
                .foregroundStyle(colors.chartColors[slice.id % colors.chartColors.count])
                .clipShape(Capsule())
                .annotation(position: .trailing) {
                    Text(formatNumber(v: slice.value))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(colors.onSurfaceVariant)
                }
                .accessibilityLabel(slice.label)
                .accessibilityValue(formatNumber(v: slice.value))
        }
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks { _ in
                AxisValueLabel()
                    .font(.caption)
                    .foregroundStyle(colors.onSurface)
            }
        }
        .frame(height: CGFloat(slices.count) * 36)
    }
}

struct ReportDonutChart: View {
    let points: [ChartPoint]
    @Environment(\.appColors) private var colors

    private var slices: [ChartSlice] {
        let folded: [ChartPoint] = if points.count <= maxSlices {
            points
        } else {
            Array(points.prefix(maxSlices - 1))
                + [ChartPoint(label: "Other", value: points.dropFirst(maxSlices - 1).reduce(0) { $0 + $1.value })]
        }
        return folded.enumerated().map { ChartSlice(id: $0.offset, label: $0.element.label, value: $0.element.value) }
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.base) {
                donut.frame(width: 150, height: 150)
                legend
            }
            VStack(spacing: Spacing.base) {
                donut.frame(width: 150, height: 150)
                legend
            }
        }
    }

    // No centre total: the measure may be an average, and averages do not add up.
    private var donut: some View {
        Chart(slices) { slice in
            SectorMark(angle: .value("Value", slice.value), innerRadius: .ratio(0.56))
                .foregroundStyle(colors.chartColors[slice.id % colors.chartColors.count])
                .accessibilityLabel(slice.label)
                .accessibilityValue(formatNumber(v: slice.value))
        }
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            ForEach(slices) { slice in
                HStack(spacing: Spacing.xs) {
                    Circle()
                        .fill(colors.chartColors[slice.id % colors.chartColors.count])
                        .frame(width: 10, height: 10)
                    Text(slice.label)
                        .foregroundStyle(colors.onSurface)
                        .lineLimit(1)
                    Spacer(minLength: Spacing.xs)
                    Text(formatNumber(v: slice.value))
                        .foregroundStyle(colors.onSurfaceVariant)
                }
                .font(.caption)
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
