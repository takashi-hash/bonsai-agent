import AgentCore
import AgentUI
import Foundation

/// Keeps the conversations between launches: one JSON file each in the library's Conversations
/// folder, the id of the one shown last in the preferences, and the computation of that one in
/// LastConversation.safetensors beside the files (written when the app quits, read at the next
/// launch so the first message needs no reading of the history).
enum ConversationStorage {
    static let lastKey = "lastConversation"

    static var folder: URL { LibraryFolder.url.appending(path: "Conversations") }
    static var cacheFile: URL { folder.appending(path: "LastConversation.safetensors") }

    /// The saved conversations; a file that cannot be read is left alone and skipped.
    static func load() -> [ConversationRecord] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return files.filter { $0.pathExtension == "json" }.compactMap { file in
            (try? Data(contentsOf: file)).flatMap { try? decoder.decode(ConversationRecord.self, from: $0) }
        }
    }

    static var lastID: UUID? {
        UserDefaults.standard.string(forKey: lastKey).flatMap(UUID.init)
    }

    /// Where `record`'s computation is when it was the conversation shown at the last quit: the
    /// file itself says which conversation it holds (SessionStart checks that, and that the file
    /// is there), so this does not depend on the preferences (the first conversation after the
    /// install is never reported as opened, and preferences can be lost).
    static func saved(for record: ConversationRecord) -> SavedCache {
        SavedCache(file: cacheFile, conversation: record.id.uuidString)
    }

    static func apply(_ change: ConversationChange) {
        switch change {
        case .saved(let record): save(record)
        case .removed(let id): remove(id)
        case .opened(let id): UserDefaults.standard.set(id.uuidString, forKey: lastKey)
        }
    }

    /// Writes the current conversation's computation for the next launch. Nothing to do when no
    /// conversation is open or an answer is being written (the history is read again then).
    static func saveComputation(of session: any AgentConversation, id: UUID) async {
        try? await session.saveCache(to: cacheFile, conversation: id.uuidString)
    }

    private static func save(_ record: ConversationRecord) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(record) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: file(for: record.id), options: .atomic)
    }

    private static func remove(_ id: UUID) {
        try? FileManager.default.removeItem(at: file(for: id))
        if id == lastID { try? FileManager.default.removeItem(at: cacheFile) }
    }

    private static func file(for id: UUID) -> URL {
        folder.appending(path: "\(id.uuidString).json")
    }
}
