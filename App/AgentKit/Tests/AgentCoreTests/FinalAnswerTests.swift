import Testing

@testable import AgentCore

/// What goes back to the Mac that asked: the words after the last tool call (a child's too), not what
/// the model said on the way; its last words when it ended on a call.
struct FinalAnswerTests {
    static let call = ToolInvocation(name: "create_file", displayName: "ファイルを作る", arguments: [:])
    static let childCall = ToolInvocation(name: "open_page", displayName: "ページを開く", arguments: [:])

    @Test(arguments: [
        ([AgentEvent.text("調べます。"), .toolStarted(call), .toolFinished(call, result: "作成しました", seconds: 0.1), .text("\n"), .text("作りました。")], "作りました。"),
        ([.text("一段落目。"), .text("\n\n二段落目。")], "一段落目。\n\n二段落目。"),
        ([.text("頼みます。"), .inside(call, .toolStarted(childCall)), .text(" ")], "頼みます。"),
        ([.text("作ります。"), .toolStarted(call), .text(" "), .toolStarted(call)], "作ります。"),
        ([], ""),
    ])
    func theFinalAnswerIsWhatCameAfterTheLastToolCall(_ events: [AgentEvent], _ answer: String) {
        var final = FinalAnswer()
        for event in events { final.add(event) }
        #expect(final.text == answer)
    }
}
