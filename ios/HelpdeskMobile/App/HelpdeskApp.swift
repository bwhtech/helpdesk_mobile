import SwiftUI
@preconcurrency import Shared

@main
struct HelpdeskApp: App {
    @State private var dependencies = AppDependencies()
    @AppStorage("theme_mode") private var themeMode: ThemeMode = .system
    @AppStorage("color_scheme") private var colorSchemeKey: String = AppColorScheme.ocean.key

    var body: some Scene {
        WindowGroup {
            AppNavGraph()
                .environment(dependencies)
                .helpdeskTheme(themeMode: themeMode, colorSchemeKey: colorSchemeKey)
        }
    }
}

@Observable
@MainActor
final class AppDependencies {
    let authRepository: any AuthRepository = StubAuthRepository()
    let ticketRepository: any TicketRepository = StubTicketRepository()
    let agentRepository: any AgentRepository = StubAgentRepository()
    let teamRepository: any TeamRepository = StubTeamRepository()
    let reportRepository: any ReportRepository = StubReportRepository()
    let reportDataRepository: any ReportDataRepository = StubReportDataRepository()
    let reportPipeline: any ReportPipeline = StubReportPipeline()
    // The credentials store arrives with shared S4; until then the site in use is canned.
    let activeSiteUrl: String? = "https://helpdesk.example.com"
}
