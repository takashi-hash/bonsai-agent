import Foundation
import ToolKit

/// Paired Macs that are only listed, never asked: for the parent read, not run, with Macs in
/// ask_agent's menu (`Assistant.parentForInspection`, to measure its start with them).
struct ListedMacs: MacAsking {
    let listed: [AskableMac]
    let filesPerRequest = 0

    func macs() async -> [AskableMac] { listed }

    func send(_ task: String, as text: String, files: [URL], to mac: AskableMac, in conversation: UUID) async throws -> UUID {
        throw MacAskingError.notFromHere
    }

    func answer(to id: UUID) async -> MacAnswer { .failure(.failed) }
}
