import SwiftUI
@preconcurrency import Shared

struct SettingsScreen: View {
    let onLogout: () -> Void
    let onAddSite: () -> Void
    let onSiteChanged: () -> Void
    let onOpenReports: () -> Void

    @State private var viewModel: SettingsViewModel
    @State private var showsSiteSheet = false
    @Environment(ThemePreferences.self) private var themePreferences
    @Environment(AgentSwitcherViewModel.self) private var agentSwitcher
    @Environment(\.appColors) private var colors

    init(
        ticketRepository: any TicketRepository,
        authRepository: any AuthRepository,
        siteUrl: String?,
        onLogout: @escaping () -> Void,
        onAddSite: @escaping () -> Void,
        onSiteChanged: @escaping () -> Void,
        onOpenReports: @escaping () -> Void
    ) {
        self.onLogout = onLogout
        self.onAddSite = onAddSite
        self.onSiteChanged = onSiteChanged
        self.onOpenReports = onOpenReports
        _viewModel = State(initialValue: SettingsViewModel(repository: ticketRepository, authRepository: authRepository, siteUrl: siteUrl))
    }

    var body: some View {
        @Bindable var viewModel = viewModel
        List {
            Section("Active site") {
                IdentityRow(
                    title: viewModel.serverUrl.isEmpty ? "Not connected" : viewModel.serverUrl,
                    subtitle: viewModel.userEmail ?? "Loading..."
                )
                Button {
                    if viewModel.otherSites.isEmpty { onAddSite() } else { showsSiteSheet = true }
                } label: {
                    Label(
                        viewModel.otherSites.isEmpty ? "Add site" : "Switch site",
                        systemImage: viewModel.otherSites.isEmpty ? "plus" : "arrow.left.arrow.right"
                    )
                }
            }

            Section("Account") {
                LabeledContent {
                    Text(viewModel.userName.isEmpty ? "Loading..." : viewModel.userName)
                } label: {
                    Label("User", systemImage: "person")
                }
                LabeledContent {
                    Text(viewModel.userRole.isEmpty ? "N/A" : viewModel.userRole)
                } label: {
                    Label("Role", systemImage: "shield")
                }
            }

            Section("Active agent") {
                IdentityRow(
                    title: agentSwitcher.activeAgent?.name ?? "All agents",
                    subtitle: agentSwitcher.activeAgent?.email ?? "Viewing data for all agents",
                    avatarName: agentSwitcher.activeAgent?.name ?? "All"
                )
                Button(action: agentSwitcher.show) {
                    Label(agentSwitcher.activeAgent == nil ? "Select agent" : "Switch agent", systemImage: "arrow.left.arrow.right")
                }
            }

            Section("Appearance") {
                Picker("Theme", selection: Binding(get: { themePreferences.themeMode }, set: { themePreferences.setThemeMode($0) })) {
                    Text("System default").tag(ThemeMode.system)
                    Text("Light").tag(ThemeMode.light)
                    Text("Dark").tag(ThemeMode.dark)
                }
                Picker("Accent", selection: Binding(get: { themePreferences.colorSchemeKey }, set: { themePreferences.setColorScheme($0) })) {
                    ForEach(AppColorScheme.allCases) { scheme in
                        Label {
                            Text(scheme.label)
                        } icon: {
                            Image(systemName: "circle.fill").foregroundStyle(scheme.seed)
                        }
                        .tag(scheme.key)
                    }
                }
            }

            Section("Tools") {
                NavigationRow(title: "Reports", description: "Build, export and save ticket reports", systemImage: "chart.bar.doc.horizontal", action: onOpenReports)
            }

            Section("Data") {
                NavigationRow(title: "Clear cache", description: "Remove all locally cached data", systemImage: "trash") {
                    viewModel.showsClearCacheDialog = true
                }
            }

            Section("About") {
                LabeledContent {
                    Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                } label: {
                    Label("Version", systemImage: "info.circle")
                }
                LabeledContent {
                    Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "")
                } label: {
                    Label("Build", systemImage: "hammer")
                }
            }

            Section {
                Button(role: .destructive) {
                    viewModel.showsLogoutDialog = true
                } label: {
                    Label("Disconnect", systemImage: "rectangle.portrait.and.arrow.right")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(colors.surface)
        .navigationTitle(BottomNavScreen.settings.label)
        .agentChipToolbar()
        .alert("Disconnect", isPresented: $viewModel.showsLogoutDialog) {
            Button("Disconnect", role: .destructive) {
                Task { await viewModel.logout(onSiteChanged: onSiteChanged, onLogout: onLogout) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Sign out and clear all cached data?")
        }
        .alert("Clear cache", isPresented: $viewModel.showsClearCacheDialog) {
            Button("Clear", role: .destructive) { Task { await viewModel.clearCache() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Remove all locally cached data. Fresh data will be fetched on next sync.")
        }
        .sheet(isPresented: $showsSiteSheet) {
            SiteSelectorSheet(
                activeSite: SiteProfile(id: "", siteUrl: viewModel.serverUrl, userEmail: viewModel.userEmail),
                otherSites: viewModel.otherSites,
                onSiteSelected: { site in
                    Task { await viewModel.switchSite(profileId: site.id, onSiteChanged: onSiteChanged) }
                },
                onAddSite: onAddSite
            )
        }
        .task { await viewModel.observeUser() }
        .task { await viewModel.loadOtherSites() }
    }
}

private struct IdentityRow: View {
    let title: String
    let subtitle: String
    var avatarName: String?
    @Environment(\.appColors) private var colors

    var body: some View {
        HStack(spacing: Spacing.md) {
            InitialsAvatar(name: avatarName ?? title, size: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(colors.onSurface)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(colors.onSurfaceVariant)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, Spacing.xs)
        .accessibilityElement(children: .combine)
    }
}

private struct NavigationRow: View {
    let title: String
    let description: String
    let systemImage: String
    let action: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        Button(action: action) {
            HStack {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).foregroundStyle(colors.onSurface)
                        Text(description)
                            .font(.footnote)
                            .foregroundStyle(colors.onSurfaceVariant)
                    }
                } icon: {
                    Image(systemName: systemImage)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(colors.onSurfaceVariant)
                    .accessibilityHidden(true)
            }
        }
    }
}
