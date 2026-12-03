import SwiftUI
@preconcurrency import Shared

@main
struct HelpdeskApp: App {
    @State private var dependencies: AppDependencies
    @AppStorage("theme_mode") private var themeMode: ThemeMode = .system
    @AppStorage("color_scheme") private var colorSchemeKey: String = AppColorScheme.ocean.key

    init() {
        KoinIos.shared.start()
        _dependencies = State(initialValue: AppDependencies())
    }

    var body: some Scene {
        WindowGroup {
            AppNavGraph()
                .environment(dependencies)
                .helpdeskTheme(themeMode: themeMode, colorSchemeKey: colorSchemeKey)
        }
    }
}

// Every read resolves through Koin, so after a site switch it returns the new profile's repository.
@Observable
@MainActor
final class AppDependencies {
    var authRepository: any AuthRepository { Repositories.shared.auth }
    var ticketRepository: any TicketRepository { Repositories.shared.tickets }
    var agentRepository: any AgentRepository { Repositories.shared.agents }
    var teamRepository: any TeamRepository { Repositories.shared.teams }
    var reportRepository: any ReportRepository { Repositories.shared.reports }
    var reportDataRepository: any ReportDataRepository { Repositories.shared.reportData }
    let reportPipeline = ReportPipeline()
    // Shared exposes no credentials accessor yet; Settings shows no active site until it does.
    let activeSiteUrl: String? = nil
}
