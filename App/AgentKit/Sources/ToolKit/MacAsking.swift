import Foundation

/// Asks the paired Macs from a tool (ask_agent offers them beside the child agents): which Macs can
/// be asked now, a request sent to one of them, and its answer, waited for. The screen implements
/// it on its requests to other Macs (AgentUI's AgentAsking, the same requests and cards as the
/// person's "@mac:…"); the agents see only this, as they see the change history only through
/// ChangeListing. A conversation that answers another Mac's request has none: requests do not chain.
public protocol MacAsking: Sendable {
    /// At most this many files go with one request (PeerLimits).
    var filesPerRequest: Int { get }

    /// The Macs that can be asked now, in the order they were paired.
    func macs() async -> [AskableMac]

    /// Sends a request to `mac` from conversation `conversation`, where it shows as its card.
    /// - task: what the agent asked, with this Mac's paths: the card shows it.
    /// - text: what the other Mac gets: the task with the files' paths turned into their names (MacTask).
    /// - Returns: the request's id, to wait for its answer with.
    /// - Throws: MacAskingError when it cannot go.
    func send(_ task: String, as text: String, files: [URL], to mac: AskableMac, in conversation: UUID) async throws -> UUID

    /// Waits for the answer to request `id`, up to `MacAnswer.longestWait`. Stopped meanwhile (the
    /// task is cancelled), it returns `.stillRunning`: the request goes on either way, and how it
    /// ends is told in front of the person's next message. An answer returned here counts as told.
    func answer(to id: UUID) async -> MacAnswer
}
