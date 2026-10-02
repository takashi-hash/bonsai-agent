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

    @Test func cutsALongDescriptionAndKeepsTheAllowedValues() throws {
        let long = String(repeating: "あ", count: 100)
        let info = MCPToolInfo(
            name: "t",
            inputSchema: .init(properties: [
                "term": .init(type: "string", description: long),
                "mode": .init(type: "string", description: long, allowedValues: ["a", "b"]),
            ]))

        let parameters = try MCPToolSchema.parameters(of: info)
        #expect(parameters[1].description.count == 80)
        #expect(parameters[0].description.count == 80 && parameters[0].description.hasSuffix("（a、b のいずれか）"))
    }

    @Test(arguments: [
        (MCPToolInfo.Property(type: "date"), "items", MCPError.unsupportedParameter(tool: "bad", parameter: "items", type: "date")),
        (MCPToolInfo.Property(type: nil), "items", MCPError.unsupportedParameter(tool: "bad", parameter: "items", type: "不明か複数")),
        (MCPToolInfo.Property(type: "string"), "user.name", MCPError.invalidParameterName(tool: "bad", parameter: "user.name")),
    ])
    func refusesARequiredArgumentTheModelCannotPass(property: MCPToolInfo.Property, name: String, error: MCPError) {
        let info = MCPToolInfo(name: "bad", inputSchema: .init(properties: [name: property], required: [name]))

        #expect(throws: error) { try MCPToolSchema.parameters(of: info) }
    }
}
