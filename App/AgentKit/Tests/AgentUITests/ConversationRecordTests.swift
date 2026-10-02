import AgentCore
import Foundation
import Testing
import ToolKit

@testable import AgentUI

/// A record survives the trip through JSON unchanged: the transcript with its tool rows and undo
/// marks, and the history with its tool calls.
struct ConversationRecordTests {
    @Test func survivesJSON() throws {
        var transcript = ChatTranscript()
        transcript.addUserMessage("memo.txt を作って")
        for event in SampleEvents.answerWithTool { transcript.apply(event) }
        transcript.markUndoable(SampleEvents.createCall.id)
        let call = ToolCallRecord(id: "c1", name: "create_file", arguments: ["path": .string("memo.txt"), "count": .integer(1)])
        let record = ConversationRecord(
            transcript: transcript,
            history: [.user("memo.txt を作って"), .assistant("", calls: [call]), .tool(result: "作成しました", call: call), .assistant("作りました", calls: [])])
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let restored = try decoder.decode(ConversationRecord.self, from: try encoder.encode(record))

        #expect(restored.id == record.id)
        #expect(restored.transcript == record.transcript)
        #expect(restored.history == record.history)
        #expect(restored.title == "memo.txt を作って")
    }

    @Test func theTitleSkipsDroppedPathsInFront() {
        func title(_ text: String) -> String {
            var transcript = ChatTranscript()
            transcript.addUserMessage(text)
            return ConversationRecord(transcript: transcript).title
        }
        #expect(title("~/Desktop/plan.txt 来週の予定を一言で") == "来週の予定を一言で")
        #expect(title("\"~/Desktop/会議 資料.txt\" /tmp/b.txt 比べて") == "比べて")
        #expect(title("~/Desktop/plan.txt") == "~/Desktop/plan.txt")
        #expect(title("要点を教えて ~/Desktop/plan.txt") == "要点を教えて ~/Desktop/plan.txt")
    }

    /// The sidebar's filter looks in what was said; a conversation with nothing said yet has a name of its own.
    @Test func isFoundByItsTextAndNamedWhenEmpty() {
        var transcript = ChatTranscript()
        transcript.addUserMessage("今日の話")
        let record = ConversationRecord(transcript: transcript)

        #expect(record.contains("今日"))
        #expect(!record.contains("昨日"))
        #expect(ConversationRecord().title == "新しい会話")
    }

    @Test func theTitleNamesAProcedureStartedFirst() {
        var transcript = ChatTranscript()
        transcript.startProcedure(name: "monthly-report", steps: [(title: "書き出す", detail: "報告.docx")])
        transcript.addUserMessage("ありがとう")
        #expect(ConversationRecord(transcript: transcript).title == "定型処理 monthly-report")
    }
}
