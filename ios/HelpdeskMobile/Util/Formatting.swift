import Foundation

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
