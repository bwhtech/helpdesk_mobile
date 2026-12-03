import SwiftUI
@preconcurrency import Shared

struct TonalPill: View {
    let label: String
    let container: Color
    let onContainer: Color
    var systemImage: String?

    var body: some View {
        HStack(spacing: 3) {
            if let systemImage {
                Image(systemName: systemImage)
                    .imageScale(.small)
            }
            Text(label)
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(onContainer)
        .padding(.leading, systemImage == nil ? Spacing.sm : 6)
        .padding(.trailing, Spacing.sm)
        .padding(.vertical, 2)
        .background(container, in: Capsule())
        .overlay(Capsule().strokeBorder(onContainer.opacity(0.35), lineWidth: 1))
    }
}

struct StatusPill: View {
    let status: Status
    @Environment(\.appColors) private var colors

    var body: some View {
        TonalPill(
            label: status.value,
            container: status.containerColor(colors),
            onContainer: status.onContainerColor(colors),
            systemImage: status.systemImage
        )
    }
}

struct PriorityPill: View {
    let priority: Priority
    @Environment(\.appColors) private var colors

    var body: some View {
        TonalPill(
            label: priority.value,
            container: priority.containerColor(colors),
            onContainer: priority.onContainerColor(colors),
            systemImage: priority.systemImage
        )
    }
}

extension Status {
    var systemImage: String {
        switch self {
        case .open: "circle"
        case .replied: "arrowshape.turn.up.left"
        case .awaitingApproval: "hourglass"
        case .resolved: "checkmark.circle"
        case .closed: "lock"
        }
    }

    func containerColor(_ colors: AppColors) -> Color {
        switch self {
        case .open: colors.errorContainer
        case .replied: colors.tertiaryContainer
        case .awaitingApproval: colors.secondaryContainer
        case .resolved: colors.primaryContainer
        case .closed: colors.surfaceContainerHighest
        }
    }

    func onContainerColor(_ colors: AppColors) -> Color {
        switch self {
        case .open: colors.onErrorContainer
        case .replied: colors.onTertiaryContainer
        case .awaitingApproval: colors.onSecondaryContainer
        case .resolved: colors.onPrimaryContainer
        case .closed: colors.onSurfaceVariant
        }
    }
}

extension Priority {
    var systemImage: String {
        switch self {
        case .urgent: "bolt"
        case .high: "exclamationmark"
        case .medium: "minus"
        case .low: "chevron.down"
        }
    }

    func containerColor(_ colors: AppColors) -> Color {
        switch self {
        case .urgent: colors.errorContainer
        case .high: colors.tertiaryContainer
        case .medium: colors.secondaryContainer
        case .low: colors.surfaceContainerHighest
        }
    }

    func onContainerColor(_ colors: AppColors) -> Color {
        switch self {
        case .urgent: colors.onErrorContainer
        case .high: colors.onTertiaryContainer
        case .medium: colors.onSecondaryContainer
        case .low: colors.onSurfaceVariant
        }
    }
}
