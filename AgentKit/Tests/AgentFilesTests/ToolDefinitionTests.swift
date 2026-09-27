import Foundation
import Testing

@testable import AgentFiles

/// How a tool file's command and parameters are read, and what a broken one is told.
struct ToolDefinitionTests {
    let file = URL(fileURLWithPath: "/definitions/Tools/word-count.md")

    func tool(fields: String) -> String {
        "---\nname: word-count\ndescription: 行数を数える\n\(fields)\n---\n"
    }

    @Test func readsTheCommandTheParametersAndTheOptions() throws {
        let definition = try ToolDefinition(
            reading: """
                ---
                name: word-count
                description: ファイルの行数と単語数を数える
                command: /usr/bin/wc -lw {path}
                parameters:
                  path: 数えるファイルのパス
                confirm: no
                timeout: 30
                ---
                人向けのメモ
                """, file: file)

        #expect(
            definition
                == ToolDefinition(
                    name: "word-count", description: "ファイルの行数と単語数を数える", command: ["/usr/bin/wc", "-lw", "{path}"],
                    parameters: [ToolDefinition.Parameter(name: "path", description: "数えるファイルのパス")],
                    confirms: false, timeout: 30, file: file))
    }

    /// Without the options: the card is shown and a run may take a minute.
    @Test func asksAndAllowsAMinuteByDefault() throws {
        let definition = try ToolDefinition(reading: tool(fields: "command: /bin/date"), file: file)

        #expect(definition.command == ["/bin/date"])
        #expect(definition.parameters.isEmpty)
        #expect(definition.confirms)
        #expect(definition.timeout == 60)
    }

    @Test(arguments: [
        ("", "command がありません"),
        ("command: /usr/bin/wc {path}", "command の {path} が parameters にありません"),
        ("command: /usr/bin/wc\nparameters:\n  path: パス", "引数 path が command に {path} として出てきません"),
        ("command: /usr/bin/wc {path}\nparameters:\n  path:", "引数 path の説明がありません"),
        ("command: /usr/bin/wc {p.a}\nparameters:\n  p.a: パス", "引数の名前「p.a」は英数字・_・- だけ"),
        ("command: /bin/date\nconfirm: maybe", "confirm は yes か no です"),
        ("command: /bin/date\ntimeout: 0", "timeout は 1〜600 の秒数です"),
        ("command: /bin/date\nshell: true", "shell という項目はありません"),
    ])
    func saysWhatToFix(fields: String, reason: String) {
        let error = #expect(throws: DefinitionError.self) {
            try ToolDefinition(reading: tool(fields: fields), file: file)
        }
        #expect(error?.message.contains(reason) == true, "\(error?.message ?? "no error")")
    }
}
