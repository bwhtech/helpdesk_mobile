import SwiftUI

// iOS has no snackbar: a short bottom message, announced to VoiceOver, with an optional action.
struct Toast<Trigger: Equatable>: View {
    let message: String
    let trigger: Trigger
    var actionLabel: String?
    var action: () -> Void = {}
    let onTimeout: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack {
            Text(message)
                .font(.subheadline)
            Spacer()
            if let actionLabel {
                Button(actionLabel) {
                    action()
                    onTimeout()
                }
                .font(.subheadline.weight(.semibold))
                .frame(minWidth: 44, minHeight: 44)
            }
        }
        .padding(.horizontal, Spacing.base)
        .padding(.vertical, Spacing.xs)
        .frame(minHeight: 44)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: FrappeRadius.md))
        .padding(.horizontal, Spacing.base)
        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
        .task(id: trigger) {
            AccessibilityNotification.Announcement(message).post()
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { onTimeout() }
        }
    }
}
