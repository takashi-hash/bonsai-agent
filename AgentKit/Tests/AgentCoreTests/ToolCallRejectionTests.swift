import MLXLMCommon
import Testing

@testable import AgentCore

/// The error a rejected call ends the answer with: one line the person can act on, without the
/// model's raw output.
struct ToolCallRejectionTests {
    @Test func namesTheCauseAndTheLimitWithoutTheRawOutput() {
        let cutOff = RejectedToolCall(
            reason: .incompleteOutput, format: .qwen35, toolName: "create_file", rawText: "<tool_call>\n<function=create_file>\n<!DOCTYPE html>")
        let message = ToolCallRejection.error(cutOff, tools: ["create_file"], outputLimit: 8192).description
        #expect(message == "ツール create_file の呼び出しが途中で切れました（1 回の出力の上限 8,192 トークン）。ファイルを分けて作るか、短くしてください")
        #expect(!message.contains("DOCTYPE"))
    }

    /// The library reports a well-formed call to a tool that was not declared as unreadable and
    /// without its name (seen when a child with only a glossary was asked to read a file).
    @Test func aCallToAToolTheConversationLacksIsNamedWithTheToolsItHas() {
        let call = "<tool_call>\n<function=read_file>\n<parameter=path>\nnotes/a.md\n</parameter>\n</function>\n</tool_call>"
        let unreadable = RejectedToolCall(reason: .malformedSyntax, format: .qwen35, rawText: call)
        let undeclared = RejectedToolCall(reason: .undeclaredTool, format: .qwen35, toolName: "delete_file", rawText: "…")

        #expect(
            ToolCallRejection.error(unreadable, tools: ["glossary-lookup", "glossary-search"], outputLimit: nil).description
                == "持っていないツール read_file を呼ぼうとしました。使えるのは glossary-lookup、glossary-search です")
        #expect(
            ToolCallRejection.error(undeclared, tools: [], outputLimit: nil).description
                == "持っていないツール delete_file を呼ぼうとしました。この会話にツールはありません")
        // A call to a tool it has that could not be read is still that, now with the tool's name.
        #expect(
            ToolCallRejection.error(unreadable, tools: ["read_file"], outputLimit: nil).description
                == "ツール read_file の呼び出しを読み取れませんでした（malformed_syntax）")
    }
}
