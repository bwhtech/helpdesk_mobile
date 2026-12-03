import SwiftUI

struct InitialsAvatar: View {
    let name: String
    var size: CGFloat = 36
    var isSelected = false
    @Environment(\.appColors) private var colors

    var body: some View {
        let palette = [
            (colors.primaryContainer, colors.onPrimaryContainer),
            (colors.secondaryContainer, colors.onSecondaryContainer),
            (colors.tertiaryContainer, colors.onTertiaryContainer),
        ]
        let (background, foreground) = isSelected
            ? (colors.primary, colors.onPrimary)
            : palette[Int(javaHashCode(name).magnitude) % palette.count]
        Text(initialsFrom(name))
            .font((size >= 44 ? Font.headline : .caption).weight(.semibold))
            .foregroundStyle(foreground)
            .minimumScaleFactor(0.5)
            .frame(width: size, height: size)
            .background(background, in: Circle())
            .accessibilityHidden(true)
    }
}

func initialsFrom(_ name: String) -> String {
    let parts = name.split(whereSeparator: \.isWhitespace)
    return switch parts.count {
    case 0: "?"
    case 1: parts[0].prefix(2).uppercased()
    default: (parts[0].prefix(1) + parts[parts.count - 1].prefix(1)).uppercased()
    }
}

// Kotlin's String.hashCode, so a person gets the same avatar colour on both platforms.
private func javaHashCode(_ string: String) -> Int32 {
    string.utf16.reduce(Int32(0)) { $0 &* 31 &+ Int32($1) }
}
