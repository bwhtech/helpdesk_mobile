import SwiftUI

enum Spacing {
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let base: CGFloat = 16
    static let lg: CGFloat = 24
    static let xl: CGFloat = 32
    static let xl2: CGFloat = 40
}

enum FrappeRadius {
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let lg: CGFloat = 16
    static let xl: CGFloat = 24
    static let xl2: CGFloat = 28
}

enum ThemeMode: String, CaseIterable, Identifiable, Sendable {
    case system, light, dark

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

extension EnvironmentValues {
    @Entry var appColors: AppColors = .of(.ocean, isDark: false)
}

struct HelpdeskTheme: ViewModifier {
    let themeMode: ThemeMode
    let colorSchemeKey: String
    @Environment(\.colorScheme) private var systemScheme

    func body(content: Content) -> some View {
        let isDark = (themeMode.colorScheme ?? systemScheme) == .dark
        let colors = AppColors.of(.fromKey(colorSchemeKey), isDark: isDark)
        content
            .environment(\.appColors, colors)
            .tint(colors.primary)
            .preferredColorScheme(themeMode.colorScheme)
    }
}

extension View {
    func helpdeskTheme(themeMode: ThemeMode, colorSchemeKey: String) -> some View {
        modifier(HelpdeskTheme(themeMode: themeMode, colorSchemeKey: colorSchemeKey))
    }
}
