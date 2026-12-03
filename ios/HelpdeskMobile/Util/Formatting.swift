import Foundation
@preconcurrency import Shared

// Display formatting from the Android app's `util/Extensions.kt`.
extension Float {
    func formatResponseTime() -> String {
        if self < 60 { return "\(Int(self)) min" }
        if self < 1440 { return String(format: "%.1f hrs", self / 60) }
        return String(format: "%.1f days", self / 1440)
    }

    func formatResolutionTime() -> String {
        if self < 1 { return "\(Int(self * 60)) min" }
        if self < 24 { return String(format: "%.1f hrs", self) }
        return String(format: "%.1f days", self / 24)
    }

    func formatTrendPercentage() -> String {
        (self > 0 ? "+" : "") + String(format: "%.0f%%", self)
    }
}

extension KotlinInstant {
    var date: Date {
        Date(timeIntervalSince1970: TimeInterval(toEpochMilliseconds()) / 1000)
    }

    static func from(_ date: Date) -> KotlinInstant {
        KotlinInstant.companion.fromEpochMilliseconds(epochMilliseconds: Int64(date.timeIntervalSince1970 * 1000))
    }

    func toRelativeTime(now: Date = .now) -> String {
        let seconds = Int(abs(now.timeIntervalSince(date)))
        return switch seconds {
        case ..<60: "Just now"
        case ..<3600: "\(seconds / 60)m ago"
        case ..<86400: "\(seconds / 3600)h ago"
        case ..<604800: "\(seconds / 86400)d ago"
        case ..<2592000: "\(seconds / 604800)w ago"
        default: "\(seconds / 2592000)mo ago"
        }
    }
}
