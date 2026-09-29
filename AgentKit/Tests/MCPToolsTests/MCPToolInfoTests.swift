import Foundation
import Testing

@testable import MCPTools

/// How a listed tool's input schema is read: one JSON type per argument, also when the schema
/// writes it as a list or as `anyOf` branches with null, and the values it allows.
struct MCPToolInfoTests {
    @Test func readsATypeFromAListOrAnyOfBranchesWithNullAndTheValuesTheyAllow() throws {
        let json = """
            {"name": "t", "inputSchema": {"type": "object", "properties": {
                "a": {"type": ["string", "null"], "description": "名前"},
                "b": {"anyOf": [{"type": "boolean"}, {"type": "null"}], "default": null},
                "c": {"anyOf": [{"type": "string", "enum": ["x", "y"]}, {"type": "null"}]},
                "d": {"anyOf": [{"type": "string"}, {"type": "integer"}]},
                "e": {"type": "number", "enum": [1, 2.5, null]},
                "f": {"anyOf": [{"$ref": "#/$defs/Status"}, {"type": "null"}]}
            }, "required": ["a"]}}
            """
        let info = try JSONDecoder().decode(MCPToolInfo.self, from: Data(json.utf8))

        let properties = info.inputSchema.properties
        #expect(properties["a"] == .init(type: "string", description: "名前"))
        #expect(properties["b"] == .init(type: "boolean"))
        #expect(properties["c"] == .init(type: "string", allowedValues: ["x", "y"]))
        #expect(properties["d"] == .init(type: nil))
        #expect(properties["e"] == .init(type: "number", allowedValues: ["1", "2.5"]))
        #expect(properties["f"] == .init(type: nil))
        #expect(info.inputSchema.required == ["a"])
    }
}
