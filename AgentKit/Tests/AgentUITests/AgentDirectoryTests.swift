import AgentFiles
import Foundation
import Testing

@testable import AgentUI

/// The library's state: the parent's lists show the marked ones, within their limits (a skill only
/// children can read takes no place there); the filter finds any by name or description; a name
/// leads to its item only while one of that kind exists, a tool's name to its Tools/ file or its
/// MCP server, and a tool knows which agents have it; a definition outside the person's folder is
/// one that came with the app; a definition made or copied here is written and read again.
@MainActor
struct AgentDirectoryTests {
    /// A directory showing these, as the app fills it at a conversation start.
    static func directory(
        agents: [AgentDirectory.Agent] = [], skills: [AgentDirectory.Skill] = [], procedures: [ProcedureDefinition] = [],
        tools: [ToolDefinition] = [], servers: [AgentDirectory.Server] = [], listing: Listing = Listing(),
        onListingChange: @escaping @MainActor (Listing) -> Void = { _ in }
    ) -> AgentDirectory {
        let directory = AgentDirectory(folder: URL(fileURLWithPath: "/definitions"), onListingChange: onListingChange, onReload: {})
        directory.show(
            Definitions(), agents: agents, skills: skills, procedures: procedures, tools: tools, servers: servers, availableTools: [],
            problems: [], listing: listing, differsFromConversation: false)
        return directory
    }

    @Test func aDefinitionOutsideThePersonsFolderCameWithTheApp() {
        let directory = Self.directory()
        #expect(directory.isBuiltIn(URL(fileURLWithPath: "/app/BuiltIn/Agents/web.md")))
        #expect(!directory.isBuiltIn(URL(fileURLWithPath: "/definitions/Agents/files.md")))
    }

    @Test func marksForTheParentsListWithinItsLimitAndTellsTheApp() {
        var saved: [Listing] = []
        let skills = (0...DefinitionLimits.listedSkills).map { SampleDefinitions.skill("s\($0)") }
        let directory = Self.directory(skills: skills, listing: Listing(skills: Set(skills.dropLast().map(\.name)))) { saved.append($0) }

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

    /// A skill only children can read is never in the parent's list: a mark on it takes no place
    /// and it cannot be marked, so the parent's own skills keep the whole limit.
    @Test func aSkillOnlyChildrenReadTakesNoPlaceInTheParentsList() {
        let childOnly = (0..<DefinitionLimits.listedSkills).map { SampleDefinitions.skill("a\($0)", readableByParent: false) }
        let weather = SampleDefinitions.skill("weather")
        let directory = Self.directory(skills: childOnly + [weather], listing: Listing(skills: Set(childOnly.map(\.name))))

        #expect(directory.listedSkills.isEmpty)
        directory.setListed(weather, true)
        directory.setListed(childOnly[0], true)
        #expect(directory.listedSkills.map(\.name) == ["weather"])
        #expect(directory.otherSkills.count == childOnly.count)
    }

    @Test func theFilterFindsByNameOrDescriptionInAnyCase() {
        let directory = Self.directory(
            agents: [SampleDefinitions.agent("web")], skills: [SampleDefinitions.skill("weather", description: "天気を調べる"), SampleDefinitions.skill("notes", description: "議事録")],
            procedures: [SampleDefinitions.procedure("monthly-report")],
            tools: [SampleDefinitions.tool("word-count", description: "行数を数える"), SampleDefinitions.tool("convert", description: "画像を変換する")],
            servers: [SampleDefinitions.server("glossary", description: "用語集を引く", tools: ["glossary-lookup"])])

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

    /// A name written in a definition leads to the item of that kind only while one exists; a
    /// tool's name to its Tools/ file or the MCP server that offers it, and nowhere for the
    /// parent's own tools; a tool's users are the agents whose `tools` name it, a server's those
    /// that name any of its tools.
    @Test func aNameLeadsToItsItemAndAToolKnowsWhichAgentsHaveIt() {
        let directory = Self.directory(
            agents: [SampleDefinitions.agent("web", tools: ["open_page", "glossary-lookup", "glossary-add"]), SampleDefinitions.agent("files", tools: ["read_file", "word-count"])],
            skills: [SampleDefinitions.skill("weather")], tools: [SampleDefinitions.tool("word-count", description: "行数を数える")],
            servers: [SampleDefinitions.server("glossary", description: "用語集を引く", tools: ["glossary-lookup", "glossary-add"])])

        #expect(directory.item(for: "weather", kind: .skill) == LibraryItem(kind: .skill, name: "weather"))
        #expect(directory.item(for: "weather", kind: .agent) == nil, "no agent of that name")
        #expect(directory.item(for: "notes", kind: .skill) == nil)
        #expect(directory.item(forTool: "word-count") == LibraryItem(kind: .tool, name: "word-count"))
        #expect(directory.item(forTool: "glossary-lookup") == LibraryItem(kind: .server, name: "glossary"))
        #expect(directory.item(forTool: "read_file") == nil, "the parent's own tools have no page")
        #expect(directory.users(ofTool: "word-count") == ["files"])
        #expect(directory.users(ofTool: "search_web").isEmpty)
        #expect(directory.users(ofTools: ["glossary-lookup", "glossary-add"]) == ["web"], "each agent once")
    }

    /// A definition made in the window is checked (the file's reason, then a taken name), written
    /// into the person's folder at its place, and the definitions are read again (by the app) so
    /// it shows at once.
    @Test func creatingADefinitionChecksItWritesItsFileAndReloads() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "library-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        var reloads = 0
        let directory = AgentDirectory(folder: folder, onReload: { reloads += 1 })
        let taken = SampleDefinitions.agent("web").definition
        directory.show(
            Definitions(agents: [taken]), agents: [SampleDefinitions.agent("web")], skills: [], procedures: [], tools: [], servers: [], availableTools: [],
            problems: [], listing: Listing(), differsFromConversation: false)
        func agent(_ name: String, tools: [String]) -> AgentDefinition {
            AgentDefinition(name: name, description: "例", tools: tools, skills: [], instructions: "指示", file: folder)
        }

        try await directory.create(agent("notes", tools: ["read_file"]))

        let file = folder.appending(path: "Agents/notes.md")
        #expect(try String(contentsOf: file, encoding: .utf8) == agent("notes", tools: ["read_file"]).fileText)
        #expect(reloads == 1)
        await #expect(throws: CreationProblem.self) { try await directory.create(agent("web", tools: ["read_file"])) }
        await #expect(throws: CreationProblem.self) { try await directory.create(agent("memo", tools: [])) }
        #expect(reloads == 1)
    }

    /// A definition that came with the app is copied into the person's folder at its place, and
    /// the definitions are read again so the window shows the copy.
    @Test func copyingABuiltInDefinitionPutsItInThePersonsFolderAndReloads() async throws {
        let base = FileManager.default.temporaryDirectory.appending(path: "library-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: base) }
        let builtIn = base.appending(path: "app/Agents/web.md")
        try FileManager.default.createDirectory(at: builtIn.deletingLastPathComponent(), withIntermediateDirectories: true)
        try SampleDefinitions.agent("web").definition.fileText.write(to: builtIn, atomically: true, encoding: .utf8)
        var reloads = 0
        let directory = AgentDirectory(folder: base.appending(path: "mine"), onReload: { reloads += 1 })

        let copy = try await directory.copyBuiltIn(builtIn)

        #expect(copy == base.appending(path: "mine/Agents/web.md"))
        #expect(try String(contentsOf: copy, encoding: .utf8) == SampleDefinitions.agent("web").definition.fileText)
        #expect(reloads == 1)
    }
}
