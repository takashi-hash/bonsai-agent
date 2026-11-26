import AgentCore
import Foundation
import PeerLink
import Testing
import ToolKit

@testable import AgentUI

/// A record survives the trip through JSON unchanged: the transcript with its tool rows and undo
/// marks, the history with its tool calls, and the sessions with other Macs.
struct ConversationRecordTests {
    @Test func survivesJSON() throws {
        var transcript = ChatTranscript()
        transcript.addUserMessage("memo.txt を作って")
        for event in SampleEvents.answerWithTool { transcript.apply(event) }
        transcript.markUndoable(SampleEvents.createCall.id)
        let call = ToolCallRecord(id: "c1", name: "create_file", arguments: ["path": .string("memo.txt"), "count": .integer(1)])
        let reply = PeerReply(text: "作りました", files: [URL(filePath: "/work/memo.txt")], shownAt: Date(timeIntervalSince1970: 1_800_000_000))
        let asked = AskingSession(
            peerID: "mac-b", peerName: "Mac B", id: UUID(), task: "まとめて", sentAt: Date(timeIntervalSince1970: 1_800_000_000),
            state: .ended(.result(text: "できました", files: [URL(filePath: "/work/received/1a2b3c4d/表.csv")])), endingID: UUID(), told: .request,
            byAgent: true, sentFiles: ["資料.txt"])
        var record = ConversationRecord(
            transcript: transcript,
            history: [.user("memo.txt を作って"), .assistant("", calls: [call]), .tool(result: "作成しました", call: call), .assistant("作りました", calls: [])],
            peer: PeerSession(
                peerID: "mac-a", peerName: "Mac A", id: UUID(), requestID: UUID(), state: .confirming(reply),
                outgoing: .init(message: PeerMessage(.progress(.working)), files: [])))
        record.asked = [asked]
        record.peerMode = true
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let restored = try decoder.decode(ConversationRecord.self, from: try encoder.encode(record))

        #expect(restored.id == record.id)
        #expect(restored.transcript == record.transcript)
        #expect(restored.history == record.history)
        #expect(restored.peer == record.peer)
        #expect(restored.asked == [asked] && restored.peerMode)
        #expect(restored.title == "memo.txt を作って")
    }

    /// A conversation saved in the format from before the sessions with other Macs were kept
    /// still loads, as one of the person's own, with no requests and not in peer mode.
    @Test func aConversationSavedInTheEarlierFormatLoads() throws {
        let record = try Self.saved("conversation-2026-11.json")

        #expect(record.title == "memo.txt を作って")
        #expect(record.transcript.messages.map(\.kind) == [.user, .tool(running: false), .assistant, .notice(isError: false)])
        #expect(record.transcript.messages[1].undo == .available)
        #expect(record.history.count == 4 && record.contextTokens == 2_412)
        #expect(record.peer == nil && !record.isRequest && record.asked.isEmpty && !record.peerMode)
    }

    /// Requests saved by a build from before the agent could ask other Macs (no `byAgent`, no
    /// `handle`) still load, as the person's: one that came back, and one whose request still waits
    /// to go with its file.
    @Test func requestsSavedBeforeTheAgentCouldAskLoadAsThePersons() throws {
        let record = try Self.saved("conversation-asked-2026-11.json")

        #expect(record.title == "Studio への依頼: 資料.txt をまとめて")
        #expect(record.peerMode && record.asked.count == 2)
        #expect(record.asked.allSatisfy { !$0.byAgent && $0.handle == nil })
        #expect(record.asked[0].state == .ended(.result(text: "まとめました", files: [URL(filePath: "/work/received/1a2b3c4d/report.txt")])))
        #expect(record.asked[0].told == .ending && record.asked[0].endingID != nil)
        #expect(record.asked[1].state == .sending && record.asked[1].told == .request)
        #expect(record.asked[1].outgoing?.message.body == .request(text: "table.csv の合計は？"))
        #expect(record.asked[1].outgoing?.files == [URL(filePath: "/work/table.csv")])
    }

    /// A conversation as an earlier build saved it (Support/, found from #filePath).
    private static func saved(_ name: String) throws -> ConversationRecord {
        let file = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "Support/\(name)")
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(ConversationRecord.self, from: try Data(contentsOf: file))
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

    /// A request the person sent first names the conversation; one the agent's answer sent is not
    /// what the person wrote.
    @Test func theTitleNamesTheMacAskedFirstWithoutItsHandle() {
        func title(asked task: String, byAgent: Bool) -> String {
            let session = AskingSession(peerID: "mac-b", peerName: "Mac B", id: UUID(), task: task, sentAt: Date(), state: .sending, byAgent: byAgent)
            var transcript = ChatTranscript()
            transcript.addUserMessage(byAgent ? "MacBook の表と比べて" : "@mac:Mac-B 表をまとめて\n急ぎで")
            transcript.addAsked(session)
            transcript.addUserMessage("ありがとう")
            var record = ConversationRecord(transcript: transcript)
            record.asked = [session]
            return record.title
        }
        #expect(title(asked: "表をまとめて\n急ぎで", byAgent: false) == "Mac B への依頼: 表をまとめて")
        #expect(title(asked: "表の要点を教えて", byAgent: true) == "MacBook の表と比べて")
    }
}
