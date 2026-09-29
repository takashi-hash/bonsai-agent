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

    @Test func readsTheVariablesTheServerStartsWithAndWritesThemBack() throws {
        let text = "---\nname: glossary\ndescription: 用語集\ncommand: /usr/bin/python3 a.py\nenv:\n  API_KEY: s3cret\n  BASE_URL: https://x/\n---\n"
        let definition = try ServerDefinition(reading: text, file: file)

        #expect(definition.environment == ["API_KEY": "s3cret", "BASE_URL": "https://x/"])
        #expect(definition.fileText == text)
        #expect(try ServerDefinition(reading: definition.fileText, file: file) == definition)
    }

    @Test(arguments: [
        ("---\nname: glossary\ndescription: 用語集\n---\n", "command がありません"),
        ("---\nname: glossary\ndescription: 用語集\ncommand: a.py\nargs: b\n---\n", "args という項目はありません"),
        ("---\nname: glossary\ndescription: 用語集\ncommand: a.py\nenv:\n  1KEY: x\n---\n", "env の名前「1KEY」"),
    ])
    func saysWhatToFix(text: String, reason: String) {
        let error = #expect(throws: DefinitionError.self) { try ServerDefinition(reading: text, file: file) }
        #expect(error?.message.contains(reason) == true, "\(error?.message ?? "no error")")
    }
}
