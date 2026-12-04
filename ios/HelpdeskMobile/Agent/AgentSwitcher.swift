import SwiftUI
@preconcurrency import Shared

// Agent picker and its confirmations, hosted once so the toolbar chip and Settings open the same flow.
struct AgentSwitcher: ViewModifier {
    let viewModel: AgentSwitcherViewModel

    func body(content: Content) -> some View {
        @Bindable var viewModel = viewModel
        content
            .environment(viewModel)
            .sheet(isPresented: $viewModel.isVisible) {
                AgentSelectorSheet(
                    agents: viewModel.agents,
                    activeAgent: viewModel.activeAgent,
                    onAgentSelected: { agent in Task { await viewModel.setActiveAgent(agent) } }
                )
            }
            .alert(
                "Write as \(viewModel.writeKeyPromptAgent?.name ?? "")?",
                isPresented: Binding { viewModel.writeKeyPromptAgent != nil } set: { if !$0 { viewModel.writeKeyPromptAgent = nil } },
                presenting: viewModel.writeKeyPromptAgent
            ) { agent in
                Button("Issue key") { Task { await viewModel.confirmWriteKey(agent) } }
                Button("Read only") { Task { await viewModel.skipWriteKey(agent) } }
                Button("Cancel", role: .cancel) {}
            } message: { agent in
                Text("Frappe issues \(agent.name) a new API secret so replies and edits are recorded as them. Their old secret stops working, and anything else using it breaks until it is updated.\n\nRead only keeps their key untouched; you can still browse their tickets and receive their notifications.")
            }
            .alert(
                "Couldn't issue a key",
                isPresented: Binding { viewModel.agentSwitchError != nil } set: { if !$0 { viewModel.agentSwitchError = nil } },
                presenting: viewModel.agentSwitchError
            ) { _ in
                Button("OK", role: .cancel) {}
            } message: { error in
                Text("\(error)\n\nThe agent is selected read only. Issuing keys needs the System Manager role.")
            }
            .task { await viewModel.observeActiveAgent() }
            .task { await viewModel.loadAgents() }
    }
}

extension View {
    func agentSwitcher(_ viewModel: AgentSwitcherViewModel) -> some View {
        modifier(AgentSwitcher(viewModel: viewModel))
    }

    // Android's top bar chip; on iOS it sits at the leading edge of each tab's nav bar.
    func agentChipToolbar() -> some View {
        toolbar {
            ToolbarItem(placement: .topBarLeading) { AgentChip() }
        }
    }
}

// Shows which agent the app is acting as, and opens the picker to switch.
struct AgentChip: View {
    @Environment(AgentSwitcherViewModel.self) private var viewModel
    @Environment(\.appColors) private var colors

    var body: some View {
        let name = viewModel.activeAgent?.name
        Button(action: viewModel.show) {
            HStack(spacing: Spacing.xs) {
                InitialsAvatar(name: name ?? "All", size: 24)
                Text(name?.split(separator: " ").first.map(String.init) ?? "All")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(colors.onSurface)
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .imageScale(.small)
                    .foregroundStyle(colors.onSurfaceVariant)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Agent: \(name ?? "All agents")")
        .accessibilityHint("Switch agent")
    }
}

struct AgentSelectorSheet: View {
    let agents: [Agent]
    let activeAgent: Agent?
    let onAgentSelected: (Agent?) -> Void

    @State private var searchQuery = ""
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appColors) private var colors

    private var filteredAgents: [Agent] {
        let query = searchQuery.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return agents }
        return agents.filter { $0.name.localizedCaseInsensitiveContains(query) || $0.email.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        NavigationStack {
            List {
                if let activeAgent, searchQuery.isEmpty {
                    Section("Current") {
                        AgentRow(agent: activeAgent, isSelected: true) { dismiss() }
                    }
                }
                Section(activeAgent != nil && searchQuery.isEmpty ? "All agents" : "") {
                    ForEach(filteredAgents.filter { !searchQuery.isEmpty || $0.email != activeAgent?.email }, id: \.email) { agent in
                        AgentRow(agent: agent, isSelected: agent.email == activeAgent?.email) {
                            onAgentSelected(agent)
                            dismiss()
                        }
                    }
                }
                Section {
                    Button {
                        onAgentSelected(nil)
                        dismiss()
                    } label: {
                        HStack(spacing: Spacing.md) {
                            Image(systemName: "person.3")
                                .foregroundStyle(colors.onSurfaceVariant)
                                .frame(width: 40, height: 40)
                                .background(colors.surfaceContainerHighest, in: Circle())
                            Text("View all agents")
                                .foregroundStyle(colors.onSurface)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            if activeAgent == nil {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(colors.primary)
                                    .accessibilityLabel("Selected")
                            }
                        }
                    }
                    .accessibilityAddTraits(activeAgent == nil ? .isSelected : [])
                }
            }
            .overlay {
                if filteredAgents.isEmpty && !searchQuery.isEmpty {
                    ContentUnavailableView.search(text: searchQuery)
                }
            }
            .searchable(text: $searchQuery, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search agents")
            .navigationTitle("Select agent")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

private struct AgentRow: View {
    let agent: Agent
    let isSelected: Bool
    let onTap: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: Spacing.md) {
                InitialsAvatar(name: agent.name, size: 40, isSelected: isSelected)
                VStack(alignment: .leading, spacing: 2) {
                    Text(agent.name)
                        .foregroundStyle(colors.onSurface)
                        .lineLimit(1)
                    Text(agent.email)
                        .font(.footnote)
                        .foregroundStyle(colors.onSurfaceVariant)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(colors.primary)
                        .accessibilityLabel("Selected")
                }
            }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
