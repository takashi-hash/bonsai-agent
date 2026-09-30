import AgentCore
import ToolKit

/// A typical answer: one tool call, then streamed text.
enum SampleEvents {
    static let createCall = ToolInvocation(
        name: "create_file", displayName: "ファイルを作る",
        arguments: ["path": .string("memo.txt"), "text": .string("会議は10時から")], shownArgument: "memo.txt")

    static let answerWithTool: [AgentEvent] = [
        .toolStarted(createCall),
        .toolFinished(createCall, result: "作成しました: memo.txt（8文字）", seconds: 0.01),
        .text("\n"),
        .text("memo.txt を"),
        .text("作成しました。"),
        .finished(TurnStats(seconds: 4.2, passes: [])),
    ]
}
