import SwiftUI
@preconcurrency import Shared

struct ReportsListScreen: View {
    let onOpenTemplate: (Int64?) -> Void
    @State private var viewModel: ReportTemplatesViewModel
    @State private var pendingDelete: ReportTemplate?
    @Environment(\.appColors) private var colors

    init(reportRepository: any ReportRepository, onOpenTemplate: @escaping (Int64?) -> Void) {
        self.onOpenTemplate = onOpenTemplate
        _viewModel = State(initialValue: ReportTemplatesViewModel(repository: reportRepository))
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(colors.surface)
            .navigationTitle("Reports")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("New report", systemImage: "plus") { onOpenTemplate(nil) }
                }
            }
            .confirmationDialog(
                "Delete report",
                isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                titleVisibility: .visible,
                presenting: pendingDelete
            ) { target in
                Button("Delete", role: .destructive) { viewModel.deleteTemplate(id: target.id) }
                Button("Cancel", role: .cancel) {}
            } message: { target in
                Text("Remove \"\(target.name)\"? This only deletes the saved template, not any data.")
            }
            .task { await viewModel.observe() }
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.templates.isEmpty {
            ContentUnavailableView {
                Label("No saved reports", systemImage: "chart.bar.doc.horizontal")
            } description: {
                Text("Build a report, then save it here to reuse later.")
            } actions: {
                Button("Create report") { onOpenTemplate(nil) }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
        } else {
            List {
                Section {
                    ForEach(viewModel.templates, id: \.id) { template in
                        TemplateRow(
                            template: template,
                            onOpen: { onOpenTemplate(template.id) },
                            onDuplicate: { viewModel.duplicateTemplate(template) },
                            onDelete: { pendingDelete = template }
                        )
                    }
                } header: {
                    Text(countLabel(viewModel.templates.count, "saved report"))
                }
            }
            .scrollContentBackground(.hidden)
        }
    }
}

private struct TemplateRow: View {
    let template: ReportTemplate
    let onOpen: () -> Void
    let onDuplicate: () -> Void
    let onDelete: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    HStack(spacing: Spacing.sm) {
                        Text(template.name)
                            .font(.headline)
                            .foregroundStyle(colors.onSurface)
                            .lineLimit(1)
                        if let config = template.config {
                            TonalPill(
                                label: config.mode.label.uppercased(),
                                container: colors.secondaryContainer,
                                onContainer: colors.onSecondaryContainer
                            )
                        }
                    }
                    Text(template.config.map(summaryLine) ?? "Can't be opened, delete and rebuild")
                        .lineLimit(1)
                    Text("Updated \(template.updatedAt.toRelativeTime())")
                }
                .font(.footnote)
                .foregroundStyle(colors.onSurfaceVariant)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Menu {
                actions
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.title3)
                    .foregroundStyle(colors.onSurfaceVariant)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Report options")
        }
        .contextMenu { actions }
        .swipeActions {
            Button("Delete", systemImage: "trash", role: .destructive, action: onDelete)
        }
    }

    @ViewBuilder
    private var actions: some View {
        if template.config != nil {
            Button("Duplicate", systemImage: "plus.square.on.square", action: onDuplicate)
        }
        Button("Delete", systemImage: "trash", role: .destructive, action: onDelete)
    }

    private func summaryLine(_ config: ReportConfig) -> String {
        let shape = config.mode == .summary
            ? countLabel(config.aggregates.count, "measure")
            : countLabel(config.columns.count, "column")
        let filters = config.filters.isEmpty ? "no filters" : countLabel(config.filters.count, "filter")
        return "\(shape), \(filters), \(config.dateRange.label.lowercased())"
    }
}

func countLabel(_ count: Int, _ noun: String) -> String {
    count == 1 ? "\(count) \(noun)" : "\(count) \(noun)s"
}
