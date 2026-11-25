import AgentCore
import Synchronization

/// Keeps the events a tool passed on (ToolEventRelay), as "started name" / "finished name", "asked
/// <Mac's name>" and "waiting".
final class EventLog: Sendable {
    private let lines = Mutex<[String]>([])

    var all: [String] { lines.withLock { $0 } }

    func add(_ event: AgentEvent) {
        let line =
            switch event {
            case .toolStarted(let call): "started \(call.name)"
            case .toolFinished(let call, _, _): "finished \(call.name)"
            case .askedMac(_, let name, _): "asked \(name)"
            case .waitingForModel: "waiting"
            default: "other"
            }
        lines.withLock { $0.append(line) }
    }
}
