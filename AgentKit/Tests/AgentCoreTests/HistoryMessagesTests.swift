import MLXLMCommon
import Testing
import ToolKit

@testable import AgentCore

/// The session's messages and the history entries are one conversation in two shapes: what goes in
/// as `history:` comes back out unchanged, and the instructions (a system message) are not part of it.
struct HistoryMessagesTests {
    @Test func entriesComeBackFromTheSessionsMessagesUnchanged() {
        let read = ToolCallRecord(
            id: "c1", name: "read_file",
            arguments: ["path": .string("memo.txt"), "options": .object(["deep": .boolean(true), "lines": .array([.integer(1), .null])])])
        let list = ToolCallRecord(id: "c2", name: "list_folder", arguments: [:])
        let entries: [HistoryEntry] = [
            .user("memo.txt を読んで"),
            .assistant("読みます", calls: [read, list]),
            .tool(result: "会議は10時から", call: read),
            .tool(result: "memo.txt", call: list),
            .assistant("10 時からです", calls: []),
        ]

        #expect(HistoryMessages.entries(HistoryMessages.messages(entries)) == entries)
    }

    @Test func theInstructionsAreNotPartOfTheHistory() {
        #expect(HistoryMessages.entries([.system("日本語で答える"), .user("こんにちは")]) == [.user("こんにちは")])
    }
}
