import Foundation
@preconcurrency import Shared

extension Kotlinx_datetimeLocalDate {
    var date: Date {
        Calendar(identifier: .gregorian).date(from: DateComponents(year: Int(year), month: Int(month.ordinal) + 1, day: Int(day))) ?? .now
    }

    var shortLabel: String {
        date.formatted(.dateTime.day().month(.abbreviated))
    }

    static func from(_ date: Date) -> Kotlinx_datetimeLocalDate {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return Kotlinx_datetimeLocalDate(year: Int32(parts.year ?? 1970), month: Int32(parts.month ?? 1), day: Int32(parts.day ?? 1))
    }
}
