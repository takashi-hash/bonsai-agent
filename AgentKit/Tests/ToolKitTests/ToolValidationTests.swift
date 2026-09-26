import Testing
import ToolKit

struct ToolValidationTests {
    @Test func acceptsValidTools() throws {
        try ToolValidation.validate([FakeTool(name: "a"), FakeTool(name: "b_c-1")])
    }

    @Test func rejectsDuplicateNames() {
        #expect(throws: ToolError.self) { try ToolValidation.validate([FakeTool(name: "a"), FakeTool(name: "a")]) }
    }

    @Test func rejectsNonAsciiNames() {
        #expect(throws: ToolError.self) { try ToolValidation.validate([FakeTool(name: "時刻")]) }
    }

    @Test func rejectsEmptyDescription() {
        #expect(throws: ToolError.self) { try ToolValidation.validate([FakeTool(name: "a", description: " ")]) }
    }

    @Test func rejectsDuplicateParameterNames() {
        let tool = FakeTool(name: "a", parameters: [.required("x", .string, "1"), .optional("x", .integer, "2")])
        #expect(throws: ToolError.self) { try ToolValidation.validate([tool]) }
    }
}
