import Observation
@preconcurrency import Shared

// Theme mode and accent kept in the shared DataStore under Android's keys and values.
@Observable
@MainActor
final class ThemePreferences {
    private(set) var themeMode: ThemeMode = .system
    private(set) var colorSchemeKey: String = AppColorScheme.ocean.key

    func setThemeMode(_ mode: ThemeMode) {
        themeMode = mode
        Task { try? await Repositories.shared.preferences.setThemeMode(mode: mode.rawValue) }
    }

    func setColorScheme(_ key: String) {
        colorSchemeKey = key
        Task { try? await Repositories.shared.preferences.setColorScheme(scheme: key) }
    }

    func observeThemeMode() async {
        for await value in Repositories.shared.preferences.themeMode {
            themeMode = ThemeMode(rawValue: value) ?? .system
        }
    }

    func observeColorScheme() async {
        for await value in Repositories.shared.preferences.colorScheme {
            colorSchemeKey = value
        }
    }
}
