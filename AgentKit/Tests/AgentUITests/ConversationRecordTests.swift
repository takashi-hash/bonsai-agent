import AgentCore
import Foundation
import Testing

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
}
