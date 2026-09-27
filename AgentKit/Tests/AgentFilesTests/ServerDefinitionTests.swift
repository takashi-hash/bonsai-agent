import Foundation
import Testing

@testable import AgentFiles

/// How an MCP server file is read.
struct ServerDefinitionTests {
    let file = URL(fileURLWithPath: "/definitions/MCP/glossary.md")

    @Test func readsTheCommandAndWhetherToAsk() throws {
        let definition = try ServerDefinition(
            reading: "---\nname: glossary\ndescription: 用語集のサーバー\ncommand: /usr/bin/python3 ~/mcp/glossary.py\nconfirm: no\n---\n", file: file)

        #expect(
            definition
                == ServerDefinition(
                    name: "glossary", description: "用語集のサーバー", command: ["/usr/bin/python3", "~/mcp/glossary.py"],
                    confirms: false, file: file))
        #expect(try ServerDefinition(reading: "---\nname: glossary\ndescription: 用語集\ncommand: /usr/bin/python3 a.py\n---\n", file: file).confirms)
    }

    @Test(arguments: [
        ("---\nname: glossary\ndescription: 用語集\n---\n", "command がありません"),
        ("---\nname: glossary\ndescription: 用語集\ncommand: a.py\nargs: b\n---\n", "args という項目はありません"),
    ])
    func saysWhatToFix(text: String, reason: String) {
        let error = #expect(throws: DefinitionError.self) { try ServerDefinition(reading: text, file: file) }
        #expect(error?.message.contains(reason) == true, "\(error?.message ?? "no error")")
    }
}
