import AgentFiles
import Foundation
import Testing
import ToolKit

@testable import CommandTools

/// How a command from a definition file runs for the model: in the main working folder with the
/// values filled in, after the card the file asks for, and what comes back when it fails or hangs.
struct CommandToolTests {
    let path = ToolArguments(["path": .string("notes/a.md")])

    /// "line-count": `/usr/bin/wc -l {path}` unless another command is given.
    func definition(_ command: String = "/usr/bin/wc -l {path}", confirms: Bool = false, timeout: Int = 10) -> ToolDefinition {
        let words = command.split(separator: " ").map(String.init)
        return ToolDefinition(
            name: "line-count", description: "ファイルの行数を数える", command: words,
            parameters: words.contains("{path}") ? [ToolDefinition.Parameter(name: "path", description: "数えるファイルのパス")] : [],
            confirms: confirms, timeout: timeout, file: URL(fileURLWithPath: "/definitions/Tools/line-count.md"))
    }

    func tool(_ definition: ToolDefinition, in folder: TestFolder, approver: RecordingApprover) -> CommandTool {
        CommandTool(definition: definition, folders: InMemoryWorkingFolders([folder.work]), approver: approver, home: folder.root)
    }

    /// Relative paths start in the main working folder and "~/" in the home folder; `confirm: no`
    /// asks nobody, except in peer mode (a conversation that holds the other Mac's text, or an
    /// answer its reply came into).
    @Test func runsInTheMainWorkingFolderWithTheValuesFilledIn() async throws {
        let folder = try TestFolder()
        defer { folder.remove() }
        let approver = RecordingApprover(approves: false)
        let tool = tool(definition(), in: folder, approver: approver)

        #expect(try await tool.call(path) == "3 notes/a.md")
        #expect(try await tool.call(ToolArguments(["path": .string("~/work/notes/a.md")])) == "3 \(folder.work.path)/notes/a.md")
        #expect(await approver.requests.isEmpty)

        await ToolCallContext.$conversation.withValue(ConversationScope(id: UUID(), peerMode: true)) {
            await #expect(throws: CommandToolError.refused) { try await tool.call(path) }
        }
        let reply = TurnRecord()
        reply.noteUntrustedText(from: .otherMac)
        await ToolCallContext.$turn.withValue(reply) {
            await #expect(throws: CommandToolError.refused) { try await tool.call(path) }
        }
        #expect(await approver.requests.map(\.action) == ["コマンドを実行", "コマンドを実行"])
    }

    /// The card shows the command as it will run. A refusal is told to the model like the file
    /// tools' and noted in the answer's record (a child agent's report says so).
    @Test func asksFirstAndStopsWhenThePersonRefuses() async throws {
        let folder = try TestFolder()
        defer { folder.remove() }
        let approver = RecordingApprover(approves: false)
        let tool = tool(definition(confirms: true), in: folder, approver: approver)
        let turn = TurnRecord()

        let error = await ToolCallContext.$turn.withValue(turn) {
            await #expect(throws: CommandToolError.self) { try await tool.call(path) }
        }

        #expect(error == .refused)
        let request = await approver.requests.first
        #expect(request?.action == "コマンドを実行")
        #expect(request?.target == "/usr/bin/wc -l notes/a.md")
        #expect(request?.detail == "ツール line-count（ファイルの行数を数える）。元に戻せません")
        #expect(turn.refusals == 1)
        // Not asked again in the same answer.
        await ToolCallContext.$turn.withValue(turn) { _ = await #expect(throws: CommandToolError.self) { try await tool.call(path) } }
        #expect(await approver.requests.count == 1)
    }

    /// A status other than 0 is a failure, with what the program wrote to its standard error.
    @Test func aFailedCommandTellsWhatItWroteToStandardError() async throws {
        let folder = try TestFolder()
        defer { folder.remove() }
        let tool = tool(definition(), in: folder, approver: RecordingApprover(approves: true))

        let error = await #expect(throws: CommandToolError.self) {
            try await tool.call(ToolArguments(["path": .string("missing.md")]))
        }

        guard case .failed(let status, let output) = error else {
            Issue.record("\(String(describing: error))")
            return
        }
        #expect(status == 1)
        #expect(output.contains("missing.md"))
    }

    /// The program is stopped at the timeout, not waited for.
    @Test func stopsACommandThatTakesTooLong() async throws {
        let folder = try TestFolder()
        defer { folder.remove() }
        let tool = tool(definition("/bin/sleep 3", timeout: 1), in: folder, approver: RecordingApprover(approves: true))
        let start = Date()

        let error = await #expect(throws: CommandToolError.self) { try await tool.call(ToolArguments([:])) }

        #expect(error == .timedOut(seconds: 1))
        #expect(Date().timeIntervalSince(start) < 2.5)
    }
}
