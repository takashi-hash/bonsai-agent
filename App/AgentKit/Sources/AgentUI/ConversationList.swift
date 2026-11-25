public import AgentCore
public import Foundation
public import Observation

/// The conversations the app has, newest last used first, and which one the chat shows. Starting a
/// new one reuses the current one while it is still empty, so empty conversations do not pile up.
/// Requests from another Mac are conversations here too (RequestServer adds and updates them), but
/// never the chat's: the window shows them read-only beside it (ChatModel.shownRequest).
/// Every change is reported to `onChange` (the app saves it). The list does not talk to the model:
/// ChatModel opens a record's history when it switches, and leaves the live session here so the
/// app can save its computation when it quits.
@MainActor
@Observable
public final class ConversationList {
    private(set) var records: [ConversationRecord]
    private(set) var currentID: UUID
    /// The model's side of the current record while the chat has it open.
    public internal(set) var session: (any AgentConversation)?
    /// The chat is answering, carrying out a procedure or handing the conversation over: the app's
    /// data must not be erased under it (EraseDataView waits).
    public internal(set) var isWorking = false
    private let onChange: @MainActor (ConversationChange) -> Void

    /// - records: the saved conversations; a new one is added when none of them is the person's own.
    /// - currentID: the one to show; the one used last when nil, unknown or a request.
    public init(
        records: [ConversationRecord] = [], currentID: UUID? = nil,
        onChange: @escaping @MainActor (ConversationChange) -> Void = { _ in }
    ) {
        self.onChange = onChange
        let chats = records.filter { !$0.isRequest }
        if let current = chats.first(where: { $0.id == currentID }) ?? Self.newest(of: chats) {
            self.records = records
            self.currentID = current.id
        } else {
            let first = ConversationRecord()
            self.records = records + [first]
            self.currentID = first.id
        }
    }

    /// The record the chat shows.
    public var current: ConversationRecord {
        records.first { $0.id == currentID } ?? records[0]
    }

    func record(_ id: UUID) -> ConversationRecord? {
        records.first { $0.id == id }
    }

    /// Puts the record back, marked as used now.
    func update(_ record: ConversationRecord) {
        guard let index = records.firstIndex(where: { $0.id == record.id }) else { return }
        var record = record
        record.updatedAt = Date()
        records[index] = record
        onChange(.saved(record))
    }

    /// Adds a conversation without showing it: a request from another Mac, which runs beside the chat.
    func add(_ record: ConversationRecord) {
        records.append(record)
        onChange(.saved(record))
    }

    /// Makes a new conversation the current one (the current one itself while it is still empty).
    @discardableResult
    func startNew() -> ConversationRecord {
        if current.isEmpty { return current }
        let record = ConversationRecord()
        records.append(record)
        currentID = record.id
        onChange(.saved(record))
        onChange(.opened(record.id))
        return record
    }

    /// Makes that conversation the current one.
    func open(_ id: UUID) {
        guard records.contains(where: { $0.id == id }) else { return }
        currentID = id
        onChange(.opened(id))
    }

    /// Removes it; when it was the current one, the one used last becomes current (a new one when
    /// none of the person's own is left).
    func remove(_ id: UUID) {
        records.removeAll { $0.id == id }
        onChange(.removed(id))
        guard id == currentID else { return }
        if let newest = Self.newest(of: records.filter { !$0.isRequest }) {
            currentID = newest.id
        } else {
            let record = ConversationRecord()
            records.append(record)
            currentID = record.id
            onChange(.saved(record))
        }
        onChange(.opened(currentID))
    }

    private static func newest(of records: [ConversationRecord]) -> ConversationRecord? {
        records.max { $0.updatedAt < $1.updatedAt }
    }

    /// The conversations to list, split by day, only those containing `filter` when it is not empty.
    func groups(matching filter: String) -> [ConversationGroup] {
        ConversationGroup.groups(filter.isEmpty ? records : records.filter { $0.contains(filter) })
    }
}
