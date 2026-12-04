import SwiftUI
@preconcurrency import Shared

struct MainScreen: View {
    @Binding var pendingDeepLink: DeepLink?
    let onLogout: () -> Void
    let onAddSite: () -> Void
    let onSiteChanged: () -> Void

    @Environment(AppDependencies.self) private var dependencies
    @State private var selectedTab: BottomNavScreen = .dashboard
    @State private var ticketsPresetRequest: PresetRequest?
    @State private var ticketsPath: [Screen] = []
    @State private var settingsPath: [Screen] = []
    @State private var agentSwitcher: AgentSwitcherViewModel

    init(
        pendingDeepLink: Binding<DeepLink?>,
        agentRepository: any AgentRepository,
        onLogout: @escaping () -> Void,
        onAddSite: @escaping () -> Void,
        onSiteChanged: @escaping () -> Void
    ) {
        _pendingDeepLink = pendingDeepLink
        self.onLogout = onLogout
        self.onAddSite = onAddSite
        self.onSiteChanged = onSiteChanged
        _agentSwitcher = State(initialValue: AgentSwitcherViewModel(agentRepository: agentRepository))
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab(BottomNavScreen.dashboard.label, systemImage: BottomNavScreen.dashboard.systemImage, value: .dashboard) {
                NavigationStack {
                    DashboardScreen(
                        ticketRepository: dependencies.ticketRepository,
                        agentRepository: dependencies.agentRepository,
                        onOpenPreset: openPreset
                    )
                }
            }
            Tab(BottomNavScreen.tickets.label, systemImage: BottomNavScreen.tickets.systemImage, value: .tickets) {
                NavigationStack(path: $ticketsPath) {
                    TicketsScreen(
                        ticketRepository: dependencies.ticketRepository,
                        agentRepository: dependencies.agentRepository,
                        presetRequest: ticketsPresetRequest
                    )
                    .agentChipToolbar()
                    .navigationDestination(for: Screen.self, destination: destination)
                }
            }
            Tab(BottomNavScreen.analytics.label, systemImage: BottomNavScreen.analytics.systemImage, value: .analytics) {
                NavigationStack {
                    AnalyticsScreen(
                        ticketRepository: dependencies.ticketRepository,
                        agentRepository: dependencies.agentRepository
                    )
                    .agentChipToolbar()
                }
            }
            Tab(BottomNavScreen.leaderboard.label, systemImage: BottomNavScreen.leaderboard.systemImage, value: .leaderboard) {
                NavigationStack {
                    LeaderboardScreen(
                        ticketRepository: dependencies.ticketRepository,
                        agentRepository: dependencies.agentRepository,
                        teamRepository: dependencies.teamRepository
                    )
                    .agentChipToolbar()
                }
            }
            Tab(BottomNavScreen.settings.label, systemImage: BottomNavScreen.settings.systemImage, value: .settings) {
                NavigationStack(path: $settingsPath) {
                    SettingsScreen(
                        ticketRepository: dependencies.ticketRepository,
                        authRepository: dependencies.authRepository,
                        siteUrl: dependencies.activeSiteUrl,
                        onLogout: onLogout,
                        onAddSite: onAddSite,
                        onSiteChanged: onSiteChanged,
                        onOpenReports: { settingsPath.append(.reports) }
                    )
                    .navigationDestination(for: Screen.self, destination: destination)
                }
            }
        }
        .agentSwitcher(agentSwitcher)
        .onChange(of: pendingDeepLink, initial: true) { _, link in
            guard let link else { return }
            open(link)
            pendingDeepLink = nil
        }
    }

    @ViewBuilder
    private func destination(_ screen: Screen) -> some View {
        switch screen {
        case let .ticketDetail(ticketId, focus):
            TicketDetailScreen(
                ticketId: ticketId,
                focus: focus,
                ticketRepository: dependencies.ticketRepository,
                agentRepository: dependencies.agentRepository
            )
        case .reports:
            ReportsListScreen(reportRepository: dependencies.reportRepository) { templateId in
                settingsPath.append(.reportBuilder(templateId: templateId))
            }
        case let .reportBuilder(templateId):
            ReportBuilderScreen(
                templateId: templateId,
                reportDataRepository: dependencies.reportDataRepository,
                reportRepository: dependencies.reportRepository,
                agentRepository: dependencies.agentRepository,
                pipeline: dependencies.reportPipeline
            )
        }
    }

    private func openPreset(_ preset: TicketPreset) {
        ticketsPresetRequest = PresetRequest(preset: preset)
        ticketsPath = []
        selectedTab = .tickets
    }

    private func open(_ link: DeepLink) {
        switch link {
        case let .tab(tab):
            selectedTab = tab
        case let .ticket(ticketId, focus):
            selectedTab = .tickets
            ticketsPath = [.ticketDetail(ticketId: ticketId, focus: focus)]
        }
    }
}
