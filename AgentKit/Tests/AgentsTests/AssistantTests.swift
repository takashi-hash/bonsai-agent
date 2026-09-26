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
}
