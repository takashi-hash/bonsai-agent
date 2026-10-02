public import Foundation

/// The line put in front of each message the model is sent: it does not know the date otherwise,
/// and the instructions cannot carry it (the prelude computed from them is reused across days).
public enum MessageDate {
    public static func line(for date: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day, .weekday], from: date)
        let weekday = ["日", "月", "火", "水", "木", "金", "土"][(parts.weekday ?? 1) - 1]
        return String(format: "［今日: %04d-%02d-%02d（%@）］", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0, weekday)
    }
}
