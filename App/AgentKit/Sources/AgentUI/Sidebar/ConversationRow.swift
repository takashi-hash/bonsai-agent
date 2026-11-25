import SwiftUI

/// One conversation in the sidebar: its title and when it was last used (the time today, the day
/// otherwise), with 確認待ち while a request from another Mac waits for the person.
struct ConversationRow: View {
    let record: ConversationRecord
    /// A card in it waits for the person (one its run asked for, or the return card).
    var waitsForPerson = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(record.title).lineLimit(1)
            Spacer(minLength: 0)
            if waitsForPerson {
                SidebarBadge(text: "確認待ち", help: "ほかの Mac からの依頼が、あなたの確認を待っています")
            }
            Text(Self.when(record.updatedAt)).font(.caption).foregroundStyle(.tertiary)
        }
        .padding(.vertical, 2)
    }

    static func when(_ date: Date) -> String {
        Calendar.current.isDateInToday(date)
            ? date.formatted(date: .omitted, time: .shortened)
            : date.formatted(.dateTime.month(.defaultDigits).day())
    }
}
