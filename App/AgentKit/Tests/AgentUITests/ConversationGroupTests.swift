import Foundation
import Testing

@testable import AgentUI

/// How the sidebar splits the conversations: by when they were last used, newest first.
struct ConversationGroupTests {
    func record(_ text: String, daysAgo: Int, now: Date) -> ConversationRecord {
        var transcript = ChatTranscript()
        transcript.addUserMessage(text)
        let date = Calendar.current.date(byAdding: .day, value: -daysAgo, to: now)!
        return ConversationRecord(createdAt: date, transcript: transcript)
    }

    @Test func groupsByDayNewestFirst() {
        let now = Date()
        let records = [
            record("今日の話", daysAgo: 0, now: now), record("昨日の話", daysAgo: 1, now: now),
            record("先週の話", daysAgo: 3, now: now), record("昔の話", daysAgo: 30, now: now),
        ]

        let groups = ConversationGroup.groups(records.reversed(), now: now)

        #expect(groups.map(\.title) == ["今日", "昨日", "7 日以内", "それ以前"])
        #expect(groups.flatMap(\.records).map(\.title) == ["今日の話", "昨日の話", "先週の話", "昔の話"])
    }
}
