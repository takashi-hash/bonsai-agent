import Testing
import ToolKit

@testable import MCPTools

/// How a server's tool runs as an agent's tool: what the model sees, when the person is asked.
struct MCPToolTests {
    /// The fake server's tools by name, on a server of their own.
    private func tools(confirms: Bool, approver: any Approver) async throws -> (server: MCPServer, byName: [String: MCPTool]) {
        let server = MCPServer(definition: FakeServer.definition(confirms: confirms))
        try await server.start()
        let usable = try await server.tools(approver: approver).usable
        return (server, Dictionary(uniqueKeysWithValues: usable.map { ($0.name, $0) }))
    }

    @Test func asksBeforeAToolThatChangesSomethingAndNotBeforeAReadOnlyOne() async throws {
        let approver = RecordingApprover(approves: true)
        let (server, tools) = try await tools(confirms: true, approver: approver)
        let addNote = try #require(tools["fake-add_note"])
        #expect(addNote.displayName == "メモを足す" && addNote.symbol == "server.rack")
        #expect(addNote.description == "メモを足す")
        #expect(addNote.parameters == [.required("count", .integer, "回数"), .optional("tags", .array, "任意の札"), .required("text", .string, "本文")])
        let lookup = try #require(tools["fake-lookup"])
        #expect(lookup.description == "略語の正式名称を用語集から引く")

        #expect(try await addNote.call(ToolArguments(["text": .string("hi"), "count": .integer(2)])) == "added: hi x2")
        #expect(try await lookup.call(ToolArguments(["term": .string("HRL")])) == "HRL: 北陸物流株式会社")

        let requests = await approver.requests
        #expect(requests.map(\.action) == ["MCP のツールを実行"])
        #expect(requests.first?.target == "fake-add_note(count: 2, text: hi)")
        #expect(requests.first?.detail == "サーバー fake（テスト用のサーバー）。元に戻せません")
        await server.stop()
    }

    /// Every JSON type goes to the server as the schema declares it, also when the model wrote a
    /// boolean or an object as text.
    @Test func passesEachArgumentInItsDeclaredType() async throws {
        let (server, tools) = try await tools(confirms: true, approver: RecordingApprover(approves: false))
        let typed = try #require(tools["fake-typed"])
        #expect(
            typed.parameters == [
                .required("flag", .boolean, "旗"), .optional("mode", .string, "種類（a、b のいずれか）"), .optional("note", .string, "注記"),
                .optional("options", .object, "設定"), .optional("ratio", .number, "割合"),
            ])

        let asWritten = ToolArguments([
            "flag": .boolean(true), "ratio": .number(1.5), "options": .object(["a": .integer(1)]), "note": .string("n"), "mode": .string("a"),
        ])
        #expect(try await typed.call(asWritten) == #"{"flag": true, "mode": "a", "note": "n", "options": {"a": 1}, "ratio": 1.5}"#)
        let asText = ToolArguments(["flag": .string("true"), "options": .string(#"{"a": 1}"#), "ratio": .integer(2)])
        #expect(try await typed.call(asText) == #"{"flag": true, "options": {"a": 1}, "ratio": 2}"#)
        #expect(await RecordingApprover(approves: false).requests.isEmpty)
        await server.stop()
    }

    @Test func aRefusalIsReportedAndNotAskedAboutAgainInTheSameAnswer() async throws {
        let approver = RecordingApprover(approves: false)
        let (server, tools) = try await tools(confirms: true, approver: approver)
        let addNote = try #require(tools["fake-add_note"])
        let arguments = ToolArguments(["text": .string("hi"), "count": .integer(1)])
        let turn = TurnRecord()

        await ToolCallContext.$turn.withValue(turn) {
            await #expect(throws: MCPError.refused) { try await addNote.call(arguments) }
            await #expect(throws: MCPError.refused) { try await addNote.call(arguments) }
        }

        #expect(turn.refusals == 1)
        #expect(await approver.requests.count == 1)
        await server.stop()
    }

    @Test func doesNotAskWhenTheFileSaysNoAndCutsALongResult() async throws {
        let approver = RecordingApprover(approves: false)
        let (server, tools) = try await tools(confirms: false, approver: approver)
        let addNote = try #require(tools["fake-add_note"])

        let long = String(repeating: "a", count: 5_000)
        let result = try await addNote.call(ToolArguments(["text": .string(long), "count": .integer(1)]))

        let note = "…（長いので先頭だけ）"
        #expect(result.hasPrefix("added: aaa") && result.hasSuffix(note) && result.count == 4_000 + note.count)
        #expect(await approver.requests.isEmpty)
        await server.stop()
    }
}
