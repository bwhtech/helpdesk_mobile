import SwiftUI

struct PaletteFamily: Sendable {
    let l100: Color, l200: Color, l600: Color, l900: Color
    let d50: Color, d400: Color, d700: Color, d800: Color
}

enum AppColorScheme: String, CaseIterable, Identifiable, Sendable {
    case ocean, emerald, violet, slate

    var id: String { rawValue }
    var key: String { rawValue }

    var label: String {
        switch self {
        case .ocean: "Ocean Blue"
        case .emerald: "Emerald"
        case .violet: "Violet"
        case .slate: "Slate"
        }
    }

    var seed: Color {
        switch self {
        case .ocean: FrappePalette.Light.Blue.s600
        case .emerald: FrappePalette.Light.Green.s600
        case .violet: FrappePalette.Light.Violet.s500
        case .slate: FrappePalette.Light.Gray.s700
        }
    }

    static func fromKey(_ key: String) -> AppColorScheme {
        AppColorScheme(rawValue: key) ?? .ocean
    }

    var family: PaletteFamily {
        switch self {
        case .ocean: .ocean
        case .emerald: .emerald
        case .violet: .violet
        case .slate: .slate
        }
    }

    var companions: (secondary: PaletteFamily, tertiary: PaletteFamily) {
        switch self {
        case .ocean: (.cyan, .teal)
        case .emerald: (.teal, .amber)
        case .violet: (.cyan, .ocean)
        case .slate: (.ocean, .teal)
        }
    }
}

extension PaletteFamily {
    static let ocean = PaletteFamily(
        l100: FrappePalette.Light.Blue.s100, l200: FrappePalette.Light.Blue.s200,
        l600: FrappePalette.Light.Blue.s600, l900: FrappePalette.Light.Blue.s900,
        d50: FrappePalette.Dark.Blue.s50, d400: FrappePalette.Dark.Blue.s400,
        d700: FrappePalette.Dark.Blue.s700, d800: FrappePalette.Dark.Blue.s800
    )
    static let emerald = PaletteFamily(
        l100: FrappePalette.Light.Green.s100, l200: FrappePalette.Light.Green.s200,
        l600: FrappePalette.Light.Green.s600, l900: FrappePalette.Light.Green.s900,
        d50: FrappePalette.Dark.Green.s50, d400: FrappePalette.Dark.Green.s400,
        d700: FrappePalette.Dark.Green.s700, d800: FrappePalette.Dark.Green.s800
    )
    static let violet = PaletteFamily(
        l100: FrappePalette.Light.Violet.s100, l200: FrappePalette.Light.Violet.s200,
        l600: FrappePalette.Light.Violet.s600, l900: FrappePalette.Light.Violet.s900,
        d50: FrappePalette.Dark.Violet.s50, d400: FrappePalette.Dark.Violet.s400,
        d700: FrappePalette.Dark.Violet.s700, d800: FrappePalette.Dark.Violet.s800
    )
    static let slate = PaletteFamily(
        l100: FrappePalette.Light.Gray.s100, l200: FrappePalette.Light.Gray.s200,
        l600: FrappePalette.Light.Gray.s600, l900: FrappePalette.Light.Gray.s900,
        d50: FrappePalette.Dark.Gray.s50, d400: FrappePalette.Dark.Gray.s400,
        d700: FrappePalette.Dark.Gray.s700, d800: FrappePalette.Dark.Gray.s800
    )
    static let cyan = PaletteFamily(
        l100: FrappePalette.Light.Cyan.s100, l200: FrappePalette.Light.Cyan.s200,
        l600: FrappePalette.Light.Cyan.s600, l900: FrappePalette.Light.Cyan.s800,
        d50: FrappePalette.Light.Cyan.s50, d400: FrappePalette.Dark.Blue.s400,
        d700: FrappePalette.Dark.Blue.s700, d800: FrappePalette.Dark.Blue.s800
    )
    static let teal = PaletteFamily(
        l100: FrappePalette.Light.Teal.s100, l200: FrappePalette.Light.Teal.s200,
        l600: FrappePalette.Light.Teal.s600, l900: FrappePalette.Light.Teal.s800,
        d50: FrappePalette.Light.Teal.s50, d400: FrappePalette.Dark.Green.s400,
        d700: FrappePalette.Dark.Green.s700, d800: FrappePalette.Dark.Green.s800
    )
    static let amber = PaletteFamily(
        l100: FrappePalette.Light.Amber.s100, l200: FrappePalette.Light.Amber.s200,
        l600: FrappePalette.Light.Amber.s600, l900: FrappePalette.Light.Amber.s800,
        d50: FrappePalette.Dark.Amber.s50, d400: FrappePalette.Dark.Amber.s400,
        d700: FrappePalette.Dark.Amber.s700, d800: FrappePalette.Dark.Amber.s800
    )
}

struct AppColors: Sendable {
    let primary: Color, onPrimary: Color, primaryContainer: Color, onPrimaryContainer: Color
    let secondary: Color, secondaryContainer: Color, onSecondaryContainer: Color
    let tertiary: Color, tertiaryContainer: Color, onTertiaryContainer: Color
    let error: Color, errorContainer: Color, onErrorContainer: Color
    let surface: Color, onSurface: Color, onSurfaceVariant: Color
    let surfaceContainerLow: Color, surfaceContainer: Color, surfaceContainerHigh: Color, surfaceContainerHighest: Color
    let outline: Color, outlineVariant: Color

    var accentOutline: Color { primary.opacity(0.4) }

    static func of(_ scheme: AppColorScheme, isDark: Bool) -> AppColors {
        let family = scheme.family
        let (secondary, tertiary) = scheme.companions
        return isDark ? dark(family, secondary, tertiary) : light(family, secondary, tertiary)
    }

    private static func light(_ f: PaletteFamily, _ s: PaletteFamily, _ t: PaletteFamily) -> AppColors {
        let white = FrappePalette.white
        return AppColors(
            primary: f.l600, onPrimary: white, primaryContainer: f.l100, onPrimaryContainer: f.l900,
            secondary: s.l600, secondaryContainer: s.l100, onSecondaryContainer: s.l900,
            tertiary: t.l600, tertiaryContainer: t.l100, onTertiaryContainer: t.l900,
            error: FrappePalette.Light.Red.s600, errorContainer: FrappePalette.Light.Red.s100,
            onErrorContainer: FrappePalette.Light.Red.s900,
            surface: white, onSurface: FrappePalette.Light.Gray.s900,
            onSurfaceVariant: FrappePalette.Light.Gray.s700,
            surfaceContainerLow: white.mix(with: f.l600, by: 0.025),
            surfaceContainer: white.mix(with: f.l600, by: 0.05),
            surfaceContainerHigh: white.mix(with: f.l600, by: 0.08),
            surfaceContainerHighest: white.mix(with: f.l600, by: 0.12),
            outline: FrappePalette.Light.Gray.s400, outlineVariant: FrappePalette.Light.Gray.s200
        )
    }

    private static func dark(_ f: PaletteFamily, _ s: PaletteFamily, _ t: PaletteFamily) -> AppColors {
        AppColors(
            primary: f.d400, onPrimary: FrappePalette.Dark.Gray.s900,
            primaryContainer: f.d800, onPrimaryContainer: f.d50,
            secondary: s.d400, secondaryContainer: s.d800, onSecondaryContainer: s.d50,
            tertiary: t.d400, tertiaryContainer: t.d800, onTertiaryContainer: t.d50,
            error: FrappePalette.Dark.Red.s400, errorContainer: FrappePalette.Dark.Red.s800,
            onErrorContainer: FrappePalette.Dark.Red.s50,
            surface: FrappePalette.Dark.Gray.s800, onSurface: FrappePalette.Dark.Gray.s50,
            onSurfaceVariant: FrappePalette.Dark.Gray.s200,
            surfaceContainerLow: FrappePalette.Dark.Gray.s800,
            surfaceContainer: FrappePalette.Dark.Gray.s800,
            surfaceContainerHigh: FrappePalette.Dark.Gray.s700,
            surfaceContainerHighest: FrappePalette.Dark.Gray.s700,
            outline: FrappePalette.Dark.Gray.s500, outlineVariant: FrappePalette.Dark.Gray.s700
        )
    }
}
