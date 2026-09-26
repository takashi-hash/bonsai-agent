import AgentCore
import FileTools
import Foundation

/// The assistant's conversation: passes each message on, and in front of it tells the model the
/// working folders when it does not know them yet (the first message, and the first one after the
/// person changed them). Nothing is read again: the note is part of the new message.
actor AssistantConversation: AgentConversation {
    let conversation: any AgentConversation
    let workspace: FileWorkspace
    /// The folders the model was last told about.
    private var told: [String]?

    init(_ conversation: any AgentConversation, workspace: FileWorkspace) {
        self.conversation = conversation
        self.workspace = workspace
    }

    nonisolated func send(_ text: String) -> AsyncThrowingStream<AgentEvent, Error> {
        AnswerStream.run { continuation in
            for try await event in self.conversation.send(await self.withFolderNote(text)) {
                continuation.yield(event)
            }
        }
    }

    func history() async -> [HistoryEntry] {
        await conversation.history()
    }

    func saveCache(to file: URL, conversation id: String) async throws {
        try await conversation.saveCache(to: file, conversation: id)
    }

    private func withFolderNote(_ text: String) async -> String {
        let folders = await workspace.workingFolderNames()
        guard folders != told else { return text }
        defer { told = folders }
        return Assistant.folderNote(folders, changed: told != nil) + "\n" + text
    }
}
