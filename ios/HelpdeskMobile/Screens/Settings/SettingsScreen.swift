import SwiftUI
@preconcurrency import Shared

struct SettingsScreen: View {
    let onLogout: () -> Void
    let onAddSite: () -> Void
    let onSiteChanged: () -> Void
    let onOpenReports: () -> Void

    @AppStorage("theme_mode") private var themeMode: ThemeMode = .system
    @AppStorage("color_scheme") private var colorSchemeKey: String = AppColorScheme.ocean.key
    @Environment(AppDependencies.self) private var dependencies

    var body: some View {
        List {
            Section("Appearance") {
                Picker("Theme", selection: $themeMode) {
                    Text("System").tag(ThemeMode.system)
                    Text("Light").tag(ThemeMode.light)
                    Text("Dark").tag(ThemeMode.dark)
                }
                Picker("Accent", selection: $colorSchemeKey) {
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
            Section {
                Button("Reports", action: onOpenReports)
            }
            Section("Sites") {
                Button("Add site", action: onAddSite)
            }
            Section {
                Button("Sign out", role: .destructive) {
                    Task {
                        try? await dependencies.authRepository.logout()
                        onLogout()
                    }
                }
            }
        }
        .navigationTitle(BottomNavScreen.settings.label)
    }
}
