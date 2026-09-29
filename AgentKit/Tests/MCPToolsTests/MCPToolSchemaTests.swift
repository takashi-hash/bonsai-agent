import Foundation
import Testing
import ToolKit

@testable import MCPTools

/// How a listed tool's input schema becomes the model's parameters.
struct MCPToolSchemaTests {
    @Test func keepsTypedParametersInNameOrderAndDropsAnOptionalOneWithoutAType() throws {
        let info = MCPToolInfo(
            name: "add_note",
            inputSchema: .init(
                properties: [
                    "text": .init(type: "string", description: "本文。\n2 行目\t3 行目"),
                    "count": .init(type: "integer"),
                    "tags": .init(type: "array", description: "任意"),
                    "extra": .init(type: nil),
                ],
                required: ["text", "count"]))

        #expect(
            try MCPToolSchema.parameters(of: info) == [
                .required("count", .integer, ""), .optional("tags", .array, "任意"), .required("text", .string, "本文。 2 行目 3 行目"),
            ])
    }

    @Test func readsATypeFromAListOrAnyOfBranchesWithNullAndTheValuesTheyAllow() throws {
        let json = """
            {"name": "t", "inputSchema": {"type": "object", "properties": {
                "a": {"type": ["string", "null"], "description": "名前"},
                "b": {"anyOf": [{"type": "boolean"}, {"type": "null"}], "default": null},
                "c": {"anyOf": [{"type": "string", "enum": ["x", "y"]}, {"type": "null"}], "description": "種類"},
                "d": {"anyOf": [{"type": "string"}, {"type": "integer"}]},
                "e": {"type": "number", "enum": [1, 2.5]},
                "f": {"type": "object"}
            }, "required": ["f"]}}
            """
        let info = try JSONDecoder().decode(MCPToolInfo.self, from: Data(json.utf8))

        #expect(
            try MCPToolSchema.parameters(of: info) == [
                .optional("a", .string, "名前"), .optional("b", .boolean, ""), .optional("c", .string, "種類（x、y のいずれか）"),
                .optional("e", .number, "（1、2.5 のいずれか）"), .required("f", .object, ""),
            ])
    }

    @Test func cutsALongDescription() throws {
        let info = MCPToolInfo(
            name: "t", inputSchema: .init(properties: ["term": .init(type: "string", description: String(repeating: "あ", count: 100))]))

        #expect(try MCPToolSchema.parameters(of: info).first?.description.count == 80)
    }

    @Test(arguments: [
        (MCPToolInfo.Property(type: "date"), "items", MCPError.unsupportedParameter(tool: "bad", parameter: "items", type: "date")),
        (MCPToolInfo.Property(type: nil), "items", MCPError.unsupportedParameter(tool: "bad", parameter: "items", type: "型なし")),
        (MCPToolInfo.Property(type: "string"), "user.name", MCPError.invalidParameterName(tool: "bad", parameter: "user.name")),
    ])
    func refusesARequiredArgumentTheModelCannotPass(property: MCPToolInfo.Property, name: String, error: MCPError) {
        let info = MCPToolInfo(name: "bad", inputSchema: .init(properties: [name: property], required: [name]))

        #expect(throws: error) { try MCPToolSchema.parameters(of: info) }
    }
}
