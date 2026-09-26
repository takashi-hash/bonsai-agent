import SwiftUI

/// One conversation in the sidebar: its title and when it was last used (the time today, the day otherwise).
struct ConversationRow: View {
    let record: ConversationRecord

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(record.title).lineLimit(1)
            Spacer(minLength: 0)
            Text(Self.when(record.updatedAt)).font(.caption).foregroundStyle(.tertiary)
        }
        .padding(.vertical, 2)
    }

    static func when(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        calendar.isDate(date, inSameDayAs: now)
            ? date.formatted(date: .omitted, time: .shortened)
            : date.formatted(.dateTime.month(.defaultDigits).day())
    }
}
