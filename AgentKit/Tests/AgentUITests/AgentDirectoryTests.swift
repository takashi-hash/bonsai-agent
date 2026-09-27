import AgentFiles
import Foundation
import Testing

@testable import AgentUI

/// Typing "@" or "/" at the start of the input offers the agents, or the skills and procedures;
/// the parent's lists show the marked ones, within their limits; the filter finds any by name or
/// description; a definition outside the person's folder is one that came with the app; a
/// procedure chosen in the ライブラリ window waits for the chat to take it.
@MainActor
struct AgentDirectoryTests {
    static func agent(_ name: String, file: String = "/definitions/Agents/agent.md") -> AgentDirectory.Agent {
        AgentDirectory.Agent(
            definition: AgentDefinition(
                name: name, description: "テスト用", tools: [], skills: [], instructions: "", file: URL(fileURLWithPath: file)),
            skills: [])
    }

    static func skill(_ name: String, description: String = "テスト用") -> AgentDirectory.Skill {
        AgentDirectory.Skill(
            definition: SkillDefinition(
                name: name, description: description, tools: [], steps: "手順", file: URL(fileURLWithPath: "/definitions/Skills/\(name)/SKILL.md")),
            readers: [])
    }

    static func procedure(_ name: String) -> ProcedureDefinition {
        ProcedureDefinition(
            name: name, description: "報告書を作る", inputs: [ProcedureInput(key: "folder", defaultValue: "reports")],
            steps: [.collect(pattern: "{folder}/*.md")], file: URL(fileURLWithPath: "/definitions/Procedures/\(name).md"))
    }

    static func tool(_ name: String, description: String) -> AgentDirectory.Tool {
        AgentDirectory.Tool(
            definition: ToolDefinition(
                name: name, description: description, command: ["/usr/bin/\(name)", "{path}"],
                parameters: [ToolDefinition.Parameter(name: "path", description: "パス")], confirms: true, timeout: 30,
                file: URL(fileURLWithPath: "/definitions/Tools/\(name).md")),
            users: [])
    }

    static func server(_ name: String, description: String) -> AgentDirectory.Server {
        AgentDirectory.Server(
            definition: ServerDefinition(
                name: name, description: description, command: ["/usr/bin/\(name)"], confirms: true,
                file: URL(fileURLWithPath: "/definitions/MCP/\(name).md")),
            tools: [])
    }

    @Test func typingAnAtOrASlashOffersTheNamesThatMatch() {
        let directory = AgentDirectory(folder: URL(fileURLWithPath: "/definitions"))
        directory.show(
            agents: [Self.agent("web", file: "/app/BuiltIn/Agents/web.md"), Self.agent("files", file: "/definitions/Agents/files.md")],
            skills: [Self.skill("weather"), Self.skill("notes")], procedures: [Self.procedure("monthly-report")], problems: [],
            listing: Listing())

        #expect(directory.suggestions(for: "@").map(\.text) == ["@web", "@files"])
        #expect(directory.suggestions(for: "@w").map(\.text) == ["@web"])
        #expect(directory.suggestions(for: "/").map(\.text) == ["/weather", "/notes", "/monthly-report"])
        #expect(directory.suggestions(for: "/n").map(\.text) == ["/notes"])
        #expect(directory.suggestions(for: "/m").map(\.description) == ["報告書を作る"])
        #expect(directory.suggestions(for: "@web 天気").isEmpty)
        #expect(directory.suggestions(for: "天気").isEmpty)
        #expect(directory.isBuiltIn(directory.agents[0].definition.file))
        #expect(!directory.isBuiltIn(directory.agents[1].definition.file))
    }

    @Test func marksForTheParentsListWithinItsLimitAndTellsTheApp() {
        var saved: [Listing] = []
        let directory = AgentDirectory(folder: URL(fileURLWithPath: "/definitions")) { saved.append($0) }
        let skills = (0...DefinitionLimits.listedSkills).map { Self.skill("s\($0)") }
        directory.show(
            agents: [], skills: skills, procedures: [], problems: [], listing: Listing(skills: Set(skills.dropLast().map(\.name))))

        #expect(directory.listedSkills.count == DefinitionLimits.listedSkills)
        #expect(directory.otherSkills.map(\.name) == [skills.last!.name])
        directory.setListed(skills.last!, true)
        #expect(!directory.isListed(skills.last!), "the list is full")
        directory.setListed(skills[0], false)
        directory.setListed(skills.last!, true)
        #expect(directory.isListed(skills.last!))
        #expect(saved.count == 2)
        #expect(saved.last?.skills == directory.listing.skills)
    }

    @Test func theFilterFindsByNameOrDescriptionInAnyCase() {
        let directory = AgentDirectory(folder: URL(fileURLWithPath: "/definitions"))
        directory.show(
            agents: [Self.agent("web")], skills: [Self.skill("weather", description: "天気を調べる"), Self.skill("notes", description: "議事録")],
            procedures: [Self.procedure("monthly-report")],
            tools: [Self.tool("word-count", description: "行数を数える"), Self.tool("convert", description: "画像を変換する")],
            servers: [Self.server("glossary", description: "用語集を引く")], problems: [], listing: Listing())

        #expect(directory.skills(matching: "").map(\.name) == ["weather", "notes"])
        #expect(directory.skills(matching: "WEA").map(\.name) == ["weather"])
        #expect(directory.skills(matching: "議事").map(\.name) == ["notes"])
        #expect(directory.agents(matching: "eb").map(\.name) == ["web"])
        #expect(directory.procedures(matching: "報告").map(\.name) == ["monthly-report"])
        #expect(directory.procedures(matching: "天気").isEmpty)
        #expect(directory.tools(matching: "COUNT").map(\.name) == ["word-count"])
        #expect(directory.tools(matching: "変換").map(\.name) == ["convert"])
        #expect(directory.servers(matching: "用語").map(\.name) == ["glossary"])
        #expect(directory.servers(matching: "天気").isEmpty)
    }

    /// The ライブラリ window's 実行 leaves the procedure and its inputs here; the chat takes them once.
    @Test func aProcedureChosenInTheLibraryWaitsForTheChatToTakeIt() {
        let directory = AgentDirectory(folder: URL(fileURLWithPath: "/definitions"))
        let procedure = Self.procedure("monthly-report")

        directory.requestProcedure(procedure, inputs: ["folder": "reports/2026-09"])

        #expect(directory.pendingProcedure == ProcedureRequest(definition: procedure, inputs: ["folder": "reports/2026-09"]))
        #expect(directory.takeProcedureRequest()?.definition.name == "monthly-report")
        #expect(directory.pendingProcedure == nil)
        #expect(directory.takeProcedureRequest() == nil)
    }
}
