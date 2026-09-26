import AgentCore
import EvalKit
import Foundation

/// Per-turn latency, KV cache reuse and tool calls, through `Conversation` like the app. Each turn is
/// recorded the same way the agent evals record it (TurnRecorder).
enum ChatBenchmark {
    static func run(_ host: ModelHost) async throws {
        print("== chat (AgentCore.Conversation) ==")
        let plain = "日本語で簡潔に答える。"

        let chat = try await host.makeConversation(instructions: plain)
        await turn(chat, "A1 cold", "日本の首都はどこ？一言で。")
        await turn(chat, "A2 follow-up", "その都市がある地方の名前は？一言で。")
        await turn(chat, "A3 follow-up", "では大阪府の府庁所在地は？一言で。")

        let agent = try await host.makeConversation(tools: [CurrentTimeTool()], instructions: plain + "必要なときだけ道具を使う。")
        await turn(agent, "B1 tool", "今の東京の日時を教えて。")
        await turn(agent, "B2 tool", "ではニューヨークは今何時？")
        await turn(agent, "B3 no tool", "ありがとう。東京とニューヨークの時差は何時間？一言で。")

        let doc = try await host.makeConversation(instructions: plain)
        await turn(doc, "C1 long doc", "次の連絡メモを読んで、期限が1月のものを3つ挙げて。\n\n" + MemoText.make(sentences: 120))
        await turn(doc, "C2 follow-up", "その3つの担当班は？")
        await turn(doc, "C3 follow-up", "メモは全部で何件あった？数字だけ。")
        print("memory: \(Formatting.memory())")
    }

    static func turn(_ conversation: Conversation, _ label: String, _ prompt: String) async {
        let trace = await TurnRecorder.record(conversation, user: prompt)
        let tools = trace.toolCalls.map(\.name)
        let passes = trace.passes.map { "\($0.cachedPromptTokens)+\($0.newPromptTokens)" }
        print(
            "[\(label)] first text \(trace.firstTextSeconds.map(Formatting.seconds) ?? "-")  total \(Formatting.seconds(trace.totalSeconds))  tools \(tools.isEmpty ? "-" : tools.joined(separator: ","))  prompt(cached+new) per pass: \(passes.isEmpty ? "-" : passes.joined(separator: ", "))"
        )
        print("    Q: \(Formatting.line(prompt, limit: 60))")
        print("    A: \(Formatting.line(trace.answer, limit: 160))")
        if let error = trace.error { print("    ERROR: \(error)") }
    }
}
