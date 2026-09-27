import AgentFiles
import Foundation
import Testing

/// Loading the definition folders: what is loaded, what replaces what, and what is left out.
struct DefinitionsTests {
    @Test func readsEveryKindSortedByName() throws {
        let folder = TestFolder()
        try folder.write("Agents/web.md", TestFolder.agent("web", tools: "search_web, open_page"))
        try folder.write("Agents/files.md", TestFolder.agent("files"))
        try folder.write(
            "Skills/weather/SKILL.md", "---\nname: weather\ndescription: 天気を調べるとき\ntools: search_web\n---\n1. 検索する\n")
        try folder.write("Tools/word-count.md", "---\nname: word-count\ndescription: 行数を数える\ncommand: /usr/bin/wc -l {path}\nparameters:\n  path: パス\n---\n")
        try folder.write("MCP/glossary.md", "---\nname: glossary\ndescription: 用語集\ncommand: /usr/bin/python3 glossary.py\n---\n")

        let definitions = Definitions.load(from: [folder.root])

        #expect(definitions.problems.isEmpty)
        #expect(definitions.agents.map(\.name) == ["files", "web"])
        #expect(definitions.agents[1].tools == ["search_web", "open_page"])
        #expect(definitions.skills.map(\.name) == ["weather"])
        #expect(definitions.skills[0].steps == "1. 検索する")
        #expect(definitions.tools.map(\.command) == [["/usr/bin/wc", "-l", "{path}"]])
        #expect(definitions.servers.map(\.command) == [["/usr/bin/python3", "glossary.py"]])
    }

    /// The app's folder is read first and the person's last, so the person's file wins.
    @Test func aLaterFolderReplacesADefinitionWithTheSameName() throws {
        let app = TestFolder()
        let person = TestFolder()
        try app.write("Agents/web.md", TestFolder.agent("web", description: "アプリの"))
        try person.write("Agents/my-web.md", TestFolder.agent("web", description: "自分の"))

        let definitions = Definitions.load(from: [app.root, person.root])

        #expect(definitions.agents.map(\.description) == ["自分の"])
    }

    @Test(arguments: [
        ("Agents/broken.md", "name: web\n", "1 行目"),
        ("Agents/broken.md", "---\nname: web\ndescription: 例\ntools: read_file\nskill: weather\n---\n指示", "skill という項目"),
        ("Agents/broken.md", "---\nname: web\ndescription: 例\n---\n指示", "tools がありません"),
        ("Agents/broken.md", TestFolder.agent("Web"), "英小文字"),
        ("Agents/broken.md", TestFolder.agent("web", description: String(repeating: "長", count: 61)), "説明（description）が長すぎます"),
        ("Tools/broken.md", "---\nname: wc\ndescription: 数える\n---\n", "command がありません"),
        ("MCP/broken.md", "---\nname: g\ndescription: 用語集\ncommand: a\nconfirm: x\n---\n", "confirm は yes か no"),
        ("Agents/broken.md", TestFolder.agent("web", body: String(repeating: "長", count: 401)), "指示文が長すぎます"),
        ("Skills/weather/SKILL.md", "---\nname: weather\ndescription: 例\n---\n" + String(repeating: "長", count: 1_501), "手順が長すぎます"),
        ("Skills/weather/README.md", "天気の手順", "ファイルがありません"),
        ("Procedures/broken.md", TestFolder.procedure("broken", body: "1. 集める: {folder}/*.md"), "「{folder}」という入力はありません"),
    ])
    func aFileWithAProblemIsLeftOutWithTheReason(path: String, text: String, reason: String) throws {
        let folder = TestFolder()
        try folder.write(path, text)
        try folder.write("Agents/good.md", TestFolder.agent("good"))

        let definitions = Definitions.load(from: [folder.root])

        #expect(definitions.agents.map(\.name) == ["good"])
        #expect(definitions.skills.isEmpty)
        #expect(definitions.procedures.isEmpty)
        #expect(definitions.problems.count == 1)
        #expect(definitions.problems.first?.description.contains(reason) == true, "\(definitions.problems)")
    }

    /// The person starts a skill or a procedure by "/name", so a procedure named like a skill (even
    /// one from another folder) is left out with the reason; the skill stays. So is a procedure
    /// whose 子に頼む names an agent no file defines.
    @Test func readsProceduresAndLeavesOutOneNamedLikeASkillOrAskingAnUnknownAgent() throws {
        let app = TestFolder()
        let person = TestFolder()
        try app.write("Skills/weather/SKILL.md", "---\nname: weather\ndescription: 天気\n---\n手順\n")
        try person.write("Procedures/weather.md", TestFolder.procedure("weather"))
        try person.write("Procedures/monthly-report.md", TestFolder.procedure("monthly-report", body: "集める: reports/*.md\nまとめる: 報告に"))
        try person.write("Procedures/research.md", TestFolder.procedure("research", body: "子に頼む: @nobody 調べる\n書き出す: 調査.md"))

        let definitions = Definitions.load(from: [app.root, person.root])

        #expect(definitions.procedures.map(\.name) == ["monthly-report"])
        #expect(definitions.procedures.first?.steps == [.collect(pattern: "reports/*.md"), .combine(request: "報告に")])
        #expect(definitions.skills.map(\.name) == ["weather"])
        #expect(
            definitions.problems.map(\.description) == [
                "Procedures/research.md: 子に頼む: 「nobody」というエージェントはいません（Agents/nobody.md がありません）",
                "Procedures/weather.md: スキル「weather」と同じ名前です（/名前 で区別できません）",
            ])
        #expect(definitions.problems.map(\.kind) == [.procedure, .procedure])
        #expect(definitions.problem(naming: "monthly-report", as: .procedure) == "同じ名前があります")
        #expect(definitions.problem(naming: "weather", as: .procedure) == "スキル「weather」と同じ名前です（/名前 で区別できません）")
        #expect(definitions.problem(naming: "monthly-report", as: .skill) == "定型処理「monthly-report」と同じ名前です（/名前 で区別できません）")
        #expect(definitions.problem(naming: "other", as: .agent) == nil)
    }

    /// A built-in definition is copied to the same place in the person's folder, never over a file there.
    @Test func copiesADefinitionIntoAnotherFolderAtItsPlace() throws {
        let app = TestFolder()
        let person = TestFolder()
        try app.write("Agents/web.md", TestFolder.agent("web", description: "アプリの"))
        try app.write("Skills/weather/SKILL.md", "---\nname: weather\ndescription: 天気\n---\n手順\n")
        try person.write("Agents/web.md", TestFolder.agent("web", description: "自分の"))

        let agent = try Definitions.copy(app.root.appending(path: "Agents/web.md"), into: person.root)
        let skill = try Definitions.copy(app.root.appending(path: "Skills/weather/SKILL.md"), into: person.root)

        #expect(agent == person.root.appending(path: "Agents/web.md"))
        #expect(try String(contentsOf: agent, encoding: .utf8).contains("自分の"))
        #expect(skill == person.root.appending(path: "Skills/weather/SKILL.md"))
        #expect(try String(contentsOf: skill, encoding: .utf8).contains("天気"))
    }

    /// How many there are is not limited: which ones the parent's lists show is the Listing's business.
    @Test func loadsMoreDefinitionsThanTheListsHold() throws {
        let folder = TestFolder()
        for number in 1...(DefinitionLimits.listedAgents + 1) {
            try folder.write("Agents/a\(number).md", TestFolder.agent("a\(number)"))
        }

        let definitions = Definitions.load(from: [folder.root])

        #expect(definitions.agents.count == DefinitionLimits.listedAgents + 1)
        #expect(definitions.problems.isEmpty)
    }
}
