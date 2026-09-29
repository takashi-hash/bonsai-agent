import Foundation
import Testing

@testable import AgentFiles

/// A definition written as its file reads back as the same definition, for every kind; the
/// writer puts it at its place and never over a file; the check hands a form the file's reason.
struct DefinitionFileTextTests {
    let root = URL(fileURLWithPath: "/definitions")

    @Test func everyKindReadsBackFromItsFileText() throws {
        let agent = AgentDefinition(
            name: "terms", description: "略語を調べるとき", tools: ["glossary-lookup", "read_file"], skills: ["weather"],
            instructions: "日本語で簡潔に答える。\n略語は用語集で引く。", file: DefinitionKind.agent.file(named: "terms", in: root))
        let skill = SkillDefinition(
            name: "weather", description: "天気を調べるとき", tools: [], steps: "1. 検索する\n2. 読む",
            file: DefinitionKind.skill.file(named: "weather", in: root))
        let procedure = ProcedureDefinition(
            name: "monthly", description: "月次の報告を作る",
            inputs: [ProcedureInput(key: "folder", defaultValue: "notes"), ProcedureInput(key: "output", defaultValue: "報告-{年月}.md")],
            steps: [
                .collect(pattern: "{folder}/*.md"), .askAgent(name: "terms", request: "略語を正式名称に"),
                .combine(request: "一つにまとめる"), .write(path: "{output}"), .check(contains: ["要点", "詳細"]),
                .verify(requirement: "数字が入力と同じ"),
            ],
            file: DefinitionKind.procedure.file(named: "monthly", in: root))
        let tool = ToolDefinition(
            name: "line-count", description: "行数を数える", command: ["/usr/bin/wc", "-l", "{path}"],
            parameters: [ToolDefinition.Parameter(name: "path", description: "数えるファイル")], confirms: false, timeout: 30,
            file: DefinitionKind.tool.file(named: "line-count", in: root))
        let server = ServerDefinition(
            name: "glossary", description: "用語集のサーバー", command: ["/usr/bin/python3", "~/Application Support/g.py"],
            confirms: true, environment: [.init(name: "API_KEY", value: "s3cret")],
            file: DefinitionKind.server.file(named: "glossary", in: root))

        #expect(try AgentDefinition(reading: agent.fileText, file: agent.file) == agent)
        #expect(try SkillDefinition(reading: skill.fileText, file: skill.file) == skill)
        #expect(try ProcedureDefinition(reading: procedure.fileText, file: procedure.file) == procedure)
        #expect(try ToolDefinition(reading: tool.fileText, file: tool.file) == tool)
        #expect(try ServerDefinition(reading: server.fileText, file: server.file) == server)
        #expect(skill.file.path == "/definitions/Skills/weather/SKILL.md")
        #expect(server.fileText.contains("command: /usr/bin/python3 \"~/Application Support/g.py\""))
    }

    @Test func theWriterPutsAFileAtItsPlaceAndNeverOverOne() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "definitions-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let skill = SkillDefinition(name: "x", description: "例", tools: [], steps: "手順", file: DefinitionKind.skill.file(named: "x", in: root))

        let file = try DefinitionWriter.write(skill, into: root)

        #expect(file == root.appending(path: "Skills/x/SKILL.md"))
        #expect(try String(contentsOf: file, encoding: .utf8) == skill.fileText)
        #expect(throws: DefinitionWriter.Failure.exists("Skills/x/SKILL.md")) { try DefinitionWriter.write(skill, into: root) }
        let escaping = AgentDefinition(name: "../x", description: "例", tools: ["read_file"], skills: [], instructions: "指示", file: root)
        #expect(throws: DefinitionWriter.Failure.self) { try DefinitionWriter.write(escaping, into: root) }
    }

    /// The check hands the form what the file's reader would say (the reader's own tests cover the words).
    @Test func theCheckHandsAFormTheFilesReason() {
        let agent = AgentDefinition(name: "web", description: "例", tools: [], skills: [], instructions: "指示", file: root)
        #expect(DefinitionCheck.problem(in: agent) == "tools がありません")
        #expect(DefinitionCheck.problem(in: AgentDefinition(name: "web", description: "例", tools: ["read_file"], skills: [], instructions: "指示", file: root)) == nil)
    }
}
