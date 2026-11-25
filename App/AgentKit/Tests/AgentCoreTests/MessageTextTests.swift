import Foundation
import Testing

@testable import AgentCore

/// What the model is sent (the line in front of a message), and what of its answer is shown.
struct MessageTextTests {
    @Test func theDateLineHasTheDayAndTheWeekday() {
        let tokyo = TimeZone(identifier: "Asia/Tokyo")!
        // 2026-10-02 23:30 in Tokyo is still the 2nd there, the 2nd at 14:30 UTC.
        let date = ISO8601DateFormatter().date(from: "2026-10-02T14:30:00Z")!
        #expect(MessageDate.line(for: date, timeZone: tokyo) == "［今日: 2026-10-02（金）］")
        #expect(MessageDate.line(for: date.addingTimeInterval(3600), timeZone: tokyo) == "［今日: 2026-10-03（土）］")
    }

    @Test func thinkingMarksAreTakenOutEvenWhenSplit() {
        func shown(_ pieces: [String]) -> String {
            var filter = ThinkTagFilter()
            return pieces.map { filter.feed($0) }.joined() + filter.finish()
        }
        #expect(shown(["出しました。\n</think>"]) == "出しました。\n")
        #expect(shown(["出しま", "した。</th", "ink>"]) == "出しました。")
        #expect(shown(["<think>考え", "ている</think>答え"]) == "答え")
        #expect(shown(["a < b と <t", "able> はそのまま"]) == "a < b と <table> はそのまま")
        #expect(shown(["終わり<", "/thi"]) == "終わり</thi")
        #expect(shown(["<think>閉じない"]) == "")
    }
}
