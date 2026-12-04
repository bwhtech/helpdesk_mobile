import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

enum FrappePalette {
    static let white = Color(hex: 0xFFFFFF)

    enum Light {
        enum Gray {
            static let s50 = Color(hex: 0xF8F8F8), s100 = Color(hex: 0xF3F3F3), s200 = Color(hex: 0xEDEDED)
            static let s300 = Color(hex: 0xE2E2E2), s400 = Color(hex: 0xC7C7C7), s500 = Color(hex: 0x999999)
            static let s600 = Color(hex: 0x7C7C7C), s700 = Color(hex: 0x525252), s800 = Color(hex: 0x383838)
            static let s900 = Color(hex: 0x171717)
        }
        enum Blue {
            static let s50 = Color(hex: 0xF2F9FF), s100 = Color(hex: 0xE6F4FF), s200 = Color(hex: 0xC8E6FF)
            static let s600 = Color(hex: 0x007BE0), s900 = Color(hex: 0x004880)
        }
        enum Green {
            static let s50 = Color(hex: 0xF2FDF4), s100 = Color(hex: 0xE4FAEB), s200 = Color(hex: 0xC3F9D3)
            static let s600 = Color(hex: 0x278F5E), s900 = Color(hex: 0x173B2C)
        }
        enum Red {
            static let s100 = Color(hex: 0xFFE7E7), s600 = Color(hex: 0xCC2929), s900 = Color(hex: 0x6B1515)
        }
        enum Amber {
            static let s100 = Color(hex: 0xFFF7D3), s200 = Color(hex: 0xFEEDA9)
            static let s600 = Color(hex: 0xDB7706), s800 = Color(hex: 0x91400D)
        }
        enum Teal {
            static let s50 = Color(hex: 0xF0FDFA), s100 = Color(hex: 0xE6F7F4), s200 = Color(hex: 0xBAE8E1)
            static let s600 = Color(hex: 0x0B9E92), s800 = Color(hex: 0x115C57)
        }
        enum Cyan {
            static let s50 = Color(hex: 0xF5FBFC), s100 = Color(hex: 0xDDF7FF), s200 = Color(hex: 0xB3E8F7)
            static let s600 = Color(hex: 0x32A4C7), s800 = Color(hex: 0x125C73)
        }
        enum Violet {
            static let s100 = Color(hex: 0xF0EBFF), s200 = Color(hex: 0xDBD5FF)
            static let s500 = Color(hex: 0x6846E3), s600 = Color(hex: 0x5F46C7), s900 = Color(hex: 0x251959)
        }
    }

    enum Dark {
        enum Gray {
            static let s50 = Color(hex: 0xF8F8F8), s200 = Color(hex: 0xAFAFAF), s400 = Color(hex: 0x717171)
            static let s500 = Color(hex: 0x424242), s700 = Color(hex: 0x232323), s800 = Color(hex: 0x1C1C1C)
            static let s900 = Color(hex: 0x0F0F0F)
        }
        enum Blue {
            static let s50 = Color(hex: 0xC9E0F5), s400 = Color(hex: 0x3294E3)
            static let s700 = Color(hex: 0x063D71), s800 = Color(hex: 0x052B53)
        }
        enum Green {
            static let s50 = Color(hex: 0xC8F3DE), s400 = Color(hex: 0x1BA964)
            static let s700 = Color(hex: 0x035831), s800 = Color(hex: 0x0A3F27)
        }
        enum Red {
            static let s50 = Color(hex: 0xFFC1C1), s400 = Color(hex: 0xE43838), s800 = Color(hex: 0x521515)
        }
        enum Amber {
            static let s50 = Color(hex: 0xF9E8A5), s400 = Color(hex: 0xE37D00)
            static let s700 = Color(hex: 0x603007), s800 = Color(hex: 0x4B2606)
        }
        enum Violet {
            static let s50 = Color(hex: 0xDACBF7), s400 = Color(hex: 0x8867E8)
            static let s700 = Color(hex: 0x332978), s800 = Color(hex: 0x281E5D)
        }
    }

    static let launcherBackground = Color(hex: 0x052B53)
}
