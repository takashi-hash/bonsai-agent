import Testing
import ToolKit

@testable import AgentCore

struct ToolSchemaTests {
    static func parameters(of tool: any AgentTool) throws -> [String: any Sendable] {
        let function = try #require(ToolSchema.spec(for: tool)["function"] as? [String: any Sendable])
        return try #require(function["parameters"] as? [String: any Sendable])
    }

    @Test func describesNameTypesAndRequiredArguments() throws {
        let function = try #require(ToolSchema.spec(for: EchoTool())["function"] as? [String: any Sendable])
        #expect(function["name"] as? String == "echo")
        let parameters = try Self.parameters(of: EchoTool())
        #expect(parameters["required"] as? [String] == ["text"])
        let properties = try #require(parameters["properties"] as? [String: any Sendable])
        let times = try #require(properties["times"] as? [String: any Sendable])
        #expect(times["type"] as? String == "integer")
    }

    /// Required arguments are listed alphabetically, the order the template re-renders tool calls in.
    @Test func requiredArgumentsAreListedAlphabetically() throws {
        struct Create: AgentTool {
            let name = "create"
            let description = "作る"
            let parameters: [ToolParameter] = [.required("path", .string, "パス"), .required("content", .string, "中身")]
            func call(_ arguments: ToolArguments) async throws -> String { "" }
        }
        #expect(try Self.parameters(of: Create())["required"] as? [String] == ["content", "path"])
    }
}
