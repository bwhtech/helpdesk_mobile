import SwiftUI
@preconcurrency import Shared

@main
struct HelpdeskApp: App {
    @State private var dependencies: AppDependencies
    @State private var themePreferences: ThemePreferences
    @Environment(\.scenePhase) private var scenePhase

    init() {
        KoinIos.shared.start()
        _dependencies = State(initialValue: AppDependencies())
        _themePreferences = State(initialValue: ThemePreferences())
    }

    var body: some Scene {
        WindowGroup {
            AppNavGraph()
                .environment(dependencies)
                .environment(themePreferences)
                .environment(\.openURL, .webLinksOnly)
                .helpdeskTheme(themeMode: themePreferences.themeMode, colorSchemeKey: themePreferences.colorSchemeKey)
                .task { await themePreferences.observeThemeMode() }
                .task { await themePreferences.observeColorScheme() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { TicketSync.schedule() }
        }
        .backgroundTask(.appRefresh(TicketSync.taskIdentifier)) {
            await TicketSync.run()
        }
    }
}

// Customers author ticket HTML, so a link outside the web set could aim the tap at another app.
private extension OpenURLAction {
    static let webLinksOnly = OpenURLAction { url in
        ["http", "https", "mailto", "tel"].contains(url.scheme?.lowercased()) ? .systemAction : .discarded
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
    var activeSiteUrl: String? { Repositories.shared.credentials.getSiteUrl() }
}
