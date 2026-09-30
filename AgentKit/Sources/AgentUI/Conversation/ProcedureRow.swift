import AgentCore
import AgentFiles
import SwiftUI

/// A procedure run as one card, lined up with the answer text: its name, with 元に戻す once it
/// changed something (its changes are recorded under the card, as a tool call's are under its
/// row), then a line per step showing where the run is (waiting, running, done, failed) with what
/// the step works on and its note (progress, time taken, 止めました), and at the end what it made:
/// the summary and the files. A neutral panel like the tool rows; a failure adds a warning line,
/// orange on its symbol only.
struct ProcedureRow: View {
    let progress: ProcedureProgress
    let undo: ChatTranscript.Message.Undo?
    let canUndo: Bool
    let onUndo: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: DefinitionKind.procedure.symbol).foregroundStyle(.secondary).frame(width: 16)
                Text(progress.name).font(.callout.weight(.medium))
                Spacer(minLength: 0)
                UndoControl(undo: undo, canUndo: canUndo, onUndo: onUndo)
            }
            ForEach(Array(progress.steps.enumerated()), id: \.offset) { index, step in
                StepLine(number: index + 1, step: step)
            }
            if let result = progress.result {
                ResultLines(result: result)
            }
            if let error = progress.error {
                Label {
                    Text(error).font(.callout).textSelection(.enabled)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }
                .padding(.leading, 24)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.panel, in: .rect(cornerRadius: 12))
        .padding(.leading, 36)
    }

    /// One step: the symbol of its status (a spinner while it runs), "1. 集める", what it works on,
    /// and its note.
    private struct StepLine: View {
        let number: Int
        let step: ProcedureProgress.Step

        var body: some View {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                symbol.frame(width: 16)
                Text("\(number). \(step.title)").font(.callout.weight(.medium))
                Text(step.detail).font(.callout).foregroundStyle(.secondary).lineLimit(2).textSelection(.enabled)
                if let note = step.note {
                    Text(note).font(.callout).foregroundStyle(.tertiary).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
        }

        @ViewBuilder private var symbol: some View {
            switch step.status {
            case .waiting: Image(systemName: "circle").foregroundStyle(.tertiary)
            case .running: ProgressView().controlSize(.mini)
            case .done: Image(systemName: "checkmark.circle").foregroundStyle(.secondary)
            case .failed: Image(systemName: "xmark.circle").foregroundStyle(.secondary)
            }
        }
    }

    /// What the run made: the summary, each file it wrote (as the model reads the path), the time.
    private struct ResultLines: View {
        let result: ProcedureResult

        var body: some View {
            VStack(alignment: .leading, spacing: 4) {
                Text(result.summary).font(.callout).textSelection(.enabled)
                ForEach(Array(result.outputs.enumerated()), id: \.offset) { _, path in
                    Label(path, systemImage: "doc").font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                }
                Text(ElapsedTime.text(result.seconds)).font(.caption).foregroundStyle(.tertiary)
            }
            .padding(.leading, 24)
        }
    }
}
