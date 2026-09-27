import AgentFiles
import Agents
import Foundation
import Testing
import ToolKit

/// Rules every agent the app ships must follow: the parent and the children from the built-in
/// definition files. Written as tests so a change that breaks them fails `make test`, not a slow
/// evaluation run.
@MainActor
struct AssistantTests {
    let definitions = Definitions.load(from: [BuiltInDefinitions.folder])
    var setups: [AgentSetup] { Assistant.setupsForInspection(definitions, listing: .byName(of: definitions)) }

    /// The files that come with the app load, and their tools and skills fit together (a child
    /// whose tools or skills do not fit would be missing from the setups).
    @Test func theBuiltInDefinitionsAllFit() {
        #expect(definitions.problems.isEmpty, "\(definitions.problems)")
        #expect(setups.map(\.name) == ["assistant", "web"])
    }

    @Test func toolDefinitionsAreValid() throws {
        for setup in setups {
            try ToolValidation.validate(setup.tools)
        }
    }

    /// The template re-renders tool calls with arguments sorted by name. The model writes the main
    /// required argument first, so that argument must also come first alphabetically; otherwise the
    /// re-rendered history differs from what the model wrote and the whole conversation is re-read.
    @Test func theAlphabeticallyFirstArgumentIsRequired() {
        for tool in setups.flatMap(\.tools) where tool.parameters.count >= 2 {
            let first = tool.parameters.min { $0.name < $1.name }!
            #expect(first.isRequired, "\(tool.name): 「\(first.name)」が名前順で先頭なのに必須ではありません")
        }
    }

    /// Read at the start of every conversation (about 110 tokens/s; roughly 1 token per character).
    @Test func instructionsStayShort() {
        #expect(Assistant.instructions.count < 300)
    }

    /// A command from a definition file (Tools/<name>.md) reaches the child that names it; one
    /// whose program is not on this Mac is left out, and its file is reported.
    @Test func aCommandToolReachesItsChildUnlessItsProgramIsMissing() {
        func tool(_ name: String, program: String) -> ToolDefinition {
            ToolDefinition(
                name: name, description: "行数を数える", command: [program, "-l", "{path}"],
                parameters: [ToolDefinition.Parameter(name: "path", description: "パス")], confirms: false, timeout: 10,
                file: URL(fileURLWithPath: "/definitions/Tools/\(name).md"))
        }
        let counter = AgentDefinition(
            name: "counter", description: "行数を数えるとき", tools: ["line-count"], skills: [], instructions: "指示",
            file: URL(fileURLWithPath: "/definitions/Agents/counter.md"))
        let definitions = Definitions(agents: [counter], tools: [tool("ghost", program: "/no/such/program"), tool("line-count", program: "/usr/bin/wc")])

        let listing = Listing.byName(of: definitions)
        let team = Assistant.teamForInspection(definitions, listing: listing)

        #expect(team.children.map(\.name) == ["counter"])
        #expect(Assistant.setupsForInspection(definitions, listing: listing).last?.tools.map(\.name) == ["line-count"])
        #expect(
            team.problems.map(\.description)
                == ["Tools/ghost.md: command のプログラム「/no/such/program」が見つかりません（フルパスで書くか、PATH にある名前にしてください）"])
    }
}
