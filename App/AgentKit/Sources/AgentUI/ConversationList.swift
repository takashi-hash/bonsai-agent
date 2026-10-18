import AgentCore
import Foundation
import Observation

/// The conversations the app has, newest last used first, and which one the chat shows. Starting a
/// new one reuses the current one while it is still empty, so empty conversations do not pile up.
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

    /// - records: the saved conversations; an empty list gets a new one.
    /// - currentID: the one to show; the one used last when nil or unknown.
    public init(
        records: [ConversationRecord] = [], currentID: UUID? = nil,
        onChange: @escaping @MainActor (ConversationChange) -> Void = { _ in }
    ) {
        self.onChange = onChange
        if records.isEmpty {
            let first = ConversationRecord()
            self.records = [first]
            self.currentID = first.id
        } else {
            self.records = records
            let newest = records.max { $0.updatedAt < $1.updatedAt }!
            self.currentID = records.contains { $0.id == currentID } ? currentID! : newest.id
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
    /// none is left).
    func remove(_ id: UUID) {
        records.removeAll { $0.id == id }
        onChange(.removed(id))
        guard id == currentID else { return }
        if let newest = records.max(by: { $0.updatedAt < $1.updatedAt }) {
            currentID = newest.id
        } else {
            let record = ConversationRecord()
            records = [record]
            currentID = record.id
            onChange(.saved(record))
        }
        onChange(.opened(currentID))
    }

    /// The conversations to list, split by day, only those containing `filter` when it is not empty.
    func groups(matching filter: String) -> [ConversationGroup] {
        ConversationGroup.groups(filter.isEmpty ? records : records.filter { $0.contains(filter) })
    }
}
