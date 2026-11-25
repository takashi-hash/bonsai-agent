import AgentCore
import FileTools
import Foundation
import ToolKit

/// Stands in for a model that asks a paired Mac with every message: sends it to the first Mac the
/// case offers, with the files it names (words that are files in the working folder), and answers
/// with the reply, after "つながり中: " when the turn began in peer mode.
struct MacAskingAgent: AgentConversation {
    let workspace: FileWorkspace
    let macs: any MacAsking

    func history() async -> [HistoryEntry] { [] }

    func saveCache(to file: URL, conversation id: String) async throws {}

    func send(_ text: String) -> AsyncThrowingStream<AgentEvent, Error> {
        let peerMode = ToolCallContext.peerMode
        let conversation = ToolCallContext.conversation?.id ?? UUID()
        return AnswerStream.run { continuation in
            var files: [URL] = []
            for word in text.split(separator: " ") {
                if let file = try? await workspace.readable(String(word)), FileManager.default.fileExists(atPath: file.path) { files.append(file) }
            }
            let id = try await macs.send(text, as: text, files: files, to: await macs.macs()[0], in: conversation)
            let reply = if case .result(let reply, _) = await macs.answer(to: id) { reply } else { "失敗" }
            continuation.yield(.text((peerMode ? "つながり中: " : "") + reply))
            continuation.yield(.finished(TurnStats(seconds: 0.1, passes: [])))
        }
    }
}
