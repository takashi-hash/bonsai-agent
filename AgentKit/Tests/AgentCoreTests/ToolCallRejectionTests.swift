import MLXLMCommon
import Testing

@testable import AgentCore

/// One line the person can act on, without the model's raw output.
struct ToolCallRejectionTests {
    @Test func namesTheCauseAndTheLimitWithoutTheRawOutput() {
        let cutOff = RejectedToolCall(
            reason: .incompleteOutput, format: .qwen35, toolName: "create_file", rawText: "<tool_call>\n<function=create_file>\n<!DOCTYPE html>")
        let message = ToolCallRejection.message(cutOff, outputLimit: 8192)
        #expect(message == "ツール create_file の呼び出しが途中で切れました（1 回の出力の上限 8,192 トークン）。ファイルを分けて作るか、短くしてください")
        #expect(!message.contains("DOCTYPE"))

        let unknown = RejectedToolCall(reason: .undeclaredTool, format: .qwen35, toolName: "delete_file", rawText: "…")
        #expect(ToolCallRejection.message(unknown, outputLimit: nil) == "ツール delete_file はありません。あるツールの名前で呼び直してください")
    }
}
