import SwiftUI
@preconcurrency import Shared

struct ReportPreviewScreen: View {
    let result: ReportResult
    let reportName: String
    let csvText: @Sendable (ReportResult) -> String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appColors) private var colors

    var body: some View {
        NavigationStack {
            ScrollView([.horizontal, .vertical]) {
                ReportTable(result: result, columnWidth: 150, cellLineLimit: 2)
                    .padding(.bottom, Spacing.xl)
            }
            .background(colors.surface)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .principal) {
                    ReportTitle(title: reportName, subtitle: "\(result.totalRows) rows, \(result.headers.count) columns")
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                HStack(spacing: Spacing.sm) {
                    ShareLink(item: export(.csv), preview: SharePreview("\(reportName).csv")) {
                        Label("Share CSV", systemImage: "tablecells")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    ShareLink(item: export(.pdf), preview: SharePreview("\(reportName).pdf")) {
                        Label("Share PDF", systemImage: "doc.richtext")
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }
                .controlSize(.large)
                .buttonBorderShape(.capsule)
                .padding(Spacing.base)
                .background(.bar)
            }
        }
    }

    private func export(_ format: ReportExport.Format) -> ReportExport {
        ReportExport(result: result, reportName: reportName, format: format, csvText: csvText)
    }
}

struct ReportTitle: View {
    let title: String
    let subtitle: String
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.headline)
                .lineLimit(1)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(colors.onSurfaceVariant)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }
}

struct ReportTable: View {
    let result: ReportResult
    let columnWidth: CGFloat
    let cellLineLimit: Int
    var rowCap: Int?
    @Environment(\.appColors) private var colors

    private var tableWidth: CGFloat { columnWidth * CGFloat(result.headers.count) }

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
            Section {
                ForEach(Array(shownGroups.enumerated()), id: \.offset) { _, group in
                    if let label = group.label {
                        Text("\(label)  (\(group.total))")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(colors.onPrimaryContainer)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .frame(width: tableWidth, alignment: .leading)
                            .background(colors.primaryContainer)
                    }
                    ForEach(Array(group.rows.enumerated()), id: \.offset) { _, row in
                        HStack(spacing: 0) {
                            ForEach(Array(row.enumerated()), id: \.offset) { _, value in
                                cellText(value, font: .caption, lineLimit: cellLineLimit)
                            }
                        }
                        .accessibilityElement(children: .combine)
                        Divider().frame(width: tableWidth)
                    }
                }
            } header: {
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        ForEach(Array(result.headers.enumerated()), id: \.offset) { _, header in
                            cellText(header, font: .caption.weight(.semibold), lineLimit: 1)
                        }
                    }
                    .background(colors.surfaceContainerHigh)
                    Divider().frame(width: tableWidth)
                }
                .accessibilityAddTraits(.isHeader)
            }
        }
        .frame(width: tableWidth, alignment: .leading)
    }

    private func cellText(_ text: String, font: Font, lineLimit: Int) -> some View {
        Text(text)
            .font(font)
            .foregroundStyle(colors.onSurface)
            .lineLimit(lineLimit)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(width: columnWidth, alignment: .leading)
    }

    private struct ShownGroup {
        let label: String?
        let total: Int
        let rows: [[String]]
    }

    private var shownGroups: [ShownGroup] {
        var remaining = rowCap ?? Int.max
        var shown: [ShownGroup] = []
        for group in result.groups where remaining > 0 {
            let rows = Array(group.rows.prefix(remaining))
            remaining -= rows.count
            shown.append(ShownGroup(label: group.label, total: group.rows.count, rows: rows))
        }
        return shown
    }
}
