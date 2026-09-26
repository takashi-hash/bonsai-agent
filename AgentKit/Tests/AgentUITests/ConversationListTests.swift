import Foundation
import Testing

@testable import AgentUI

/// The list of conversations: starting new ones, opening and removing, and how the sidebar groups them.
@MainActor
struct ConversationListTests {
    func record(_ text: String, daysAgo: Int, now: Date) -> ConversationRecord {
        var transcript = ChatTranscript()
        transcript.addUserMessage(text)
        let date = Calendar.current.date(byAdding: .day, value: -daysAgo, to: now)!
        return ConversationRecord(createdAt: date, transcript: transcript)
    }

    @Test func aNewConversationReusesAnEmptyCurrentOne() {
        let list = ConversationList()
        let first = list.current
        #expect(list.startNew().id == first.id)
        var used = first
        used.transcript.addUserMessage("こんにちは")
        list.update(used)
        let second = list.startNew()
        #expect(second.id != first.id)
        #expect(list.currentID == second.id)
        #expect(list.records.count == 2)
    }

    @Test func removingTheCurrentOneShowsTheOneUsedLast() {
        let list = ConversationList()
        var first = list.current
        first.transcript.addUserMessage("一つ目")
        list.update(first)
        let second = list.startNew()
        list.remove(second.id)
        #expect(list.currentID == first.id)
        list.remove(first.id)
        #expect(list.records.count == 1)
        #expect(list.current.isEmpty)
    }

    /// The app hears of every change, and a saved list opens the one shown last.
    @Test func reportsChangesAndOpensTheOneShownLastAgain() {
        var changes: [String] = []
        let list = ConversationList { change in
            switch change {
            case .saved(let record): changes.append("saved \(record.title)")
            case .removed: changes.append("removed")
            case .opened: changes.append("opened")
            }
        }
        var first = list.current
        first.transcript.addUserMessage("一つ目")
        list.update(first)
        let second = list.startNew()
        list.open(first.id)
        list.remove(second.id)
        #expect(changes == ["saved 一つ目", "saved 新しい会話", "opened", "opened", "removed"])

        let reopened = ConversationList(records: [first, second], currentID: second.id)
        #expect(reopened.currentID == second.id)
        #expect(ConversationList(records: [first, second], currentID: nil).currentID == second.id, "the one used last")
    }

    @Test func groupsByDayNewestFirstAndFindsByText() {
        let now = Date()
        let records = [
            record("今日の話", daysAgo: 0, now: now), record("昨日の話", daysAgo: 1, now: now),
            record("先週の話", daysAgo: 3, now: now), record("昔の話", daysAgo: 30, now: now),
        ]

        let groups = ConversationGroup.groups(records.reversed(), now: now)

        #expect(groups.map(\.title) == ["今日", "昨日", "7 日以内", "それ以前"])
        #expect(groups.flatMap(\.records).map(\.title) == ["今日の話", "昨日の話", "先週の話", "昔の話"])
        #expect(ConversationRecord().title == "新しい会話")
        #expect(records[0].contains("今日"))
        #expect(!records[0].contains("昨日"))
    }
}
