import AgentCore
import Foundation

/// A procedure run as the chat shows it: the steps from its definition with where the run is in
/// them, and at the end what it made or why it stopped. Built from the runner's events
/// (ProcedureEvent) by the transcript, and kept in the record with the other messages.
struct ProcedureProgress: Codable, Equatable, Sendable {
    struct Step: Codable, Equatable, Sendable {
        let title: String
        /// What the step works on: as the definition writes it ("{folder}/*.md") until the step
        /// starts, then with the inputs and dates filled in ("notes/*.md").
        var detail: String
        var status: Status = .waiting
        /// What the step reports while it runs ("3 / 8"), how long it took, or "止めました".
        var note: String?
    }

    enum Status: String, Codable, Sendable {
        case waiting
        case running
        case done
        case failed
    }

    let name: String
    var steps: [Step]
    var result: ProcedureResult?
    /// Why the run ended early; shown as a warning under the steps.
    var error: String?

    init(name: String, steps: [(title: String, detail: String)]) {
        self.name = name
        self.steps = steps.map { Step(title: $0.title, detail: $0.detail) }
    }

    mutating func apply(_ event: ProcedureEvent) {
        switch event {
        case .stepStarted(let index, let detail):
            update(index) {
                $0.status = .running
                $0.detail = detail
            }
        case .progress(let index, let text):
            update(index) { $0.note = text }
        case .stepFinished(let index, let seconds):
            update(index) {
                $0.status = .done
                $0.note = String(format: "%.1f 秒", seconds)
            }
        case .finished(let result):
            self.result = result
        }
    }

    /// The run failed: the step that was running is marked, and the message kept.
    mutating func fail(_ message: String) {
        markRunningStep(note: nil)
        error = message
    }

    /// The person stopped the run.
    mutating func stop() {
        markRunningStep(note: "止めました")
    }

    private mutating func markRunningStep(note: String?) {
        guard let index = steps.firstIndex(where: { $0.status == .running }) else { return }
        steps[index].status = .failed
        if let note { steps[index].note = note }
    }

    private mutating func update(_ index: Int, _ change: (inout Step) -> Void) {
        guard steps.indices.contains(index) else { return }
        change(&steps[index])
    }
}
