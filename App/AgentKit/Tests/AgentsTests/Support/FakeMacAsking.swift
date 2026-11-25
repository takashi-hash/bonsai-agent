import Foundation
import Synchronization
import ToolKit

/// Stands in for the paired Macs (MacAsking): the Macs that can be asked now (a test may unpair
/// them), every request sent, and one answer for each (`answering`, which may wait).
final class FakeMacAsking: MacAsking {
    struct Sent: Equatable {
        let task: String
        let text: String
        let files: [URL]
        let handle: String
        let conversation: UUID
    }

    let filesPerRequest: Int
    private let answering: @Sendable (UUID) async -> MacAnswer
    private let state: Mutex<(macs: [AskableMac], sent: [Sent])>

    init(
        _ macs: [AskableMac], filesPerRequest: Int = 32,
        answering: @escaping @Sendable (UUID) async -> MacAnswer = { _ in .result("できました", files: []) }
    ) {
        self.filesPerRequest = filesPerRequest
        self.answering = answering
        state = Mutex((macs, []))
    }

    /// A Mac as the composer names it.
    static func mac(_ name: String) -> AskableMac {
        AskableMac(id: "id-\(name)", handle: "mac:" + name.split(separator: " ").joined(separator: "-"), name: name)
    }

    var sent: [Sent] { state.withLock { $0.sent } }

    func unpairAll() {
        state.withLock { $0.macs = [] }
    }

    func macs() async -> [AskableMac] {
        state.withLock { $0.macs }
    }

    func send(_ task: String, as text: String, files: [URL], to mac: AskableMac, in conversation: UUID) async throws -> UUID {
        state.withLock { $0.sent.append(Sent(task: task, text: text, files: files, handle: mac.handle, conversation: conversation)) }
        return UUID()
    }

    func answer(to id: UUID) async -> MacAnswer {
        await answering(id)
    }
}
