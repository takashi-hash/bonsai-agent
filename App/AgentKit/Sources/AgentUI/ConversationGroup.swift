import Foundation

/// The conversations of one stretch of time, as the sidebar lists them: 今日, 昨日, 7 日以内, それ以前.
struct ConversationGroup: Identifiable, Equatable {
    let title: String
    let records: [ConversationRecord]

    var id: String { title }

    /// Newest first, split by when they were last used.
    static func groups(_ records: [ConversationRecord], now: Date = Date()) -> [ConversationGroup] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let week = calendar.date(byAdding: .day, value: -7, to: today)!
        func title(_ date: Date) -> String {
            switch date {
            case today...: "今日"
            case yesterday...: "昨日"
            case week...: "7 日以内"
            default: "それ以前"
            }
        }
        let sorted = records.sorted { $0.updatedAt > $1.updatedAt }
        var groups: [ConversationGroup] = []
        for record in sorted {
            let name = title(record.updatedAt)
            if groups.last?.title == name {
                groups[groups.count - 1] = ConversationGroup(title: name, records: groups[groups.count - 1].records + [record])
            } else {
                groups.append(ConversationGroup(title: name, records: [record]))
            }
        }
        return groups
    }
}
