/// What a procedure run reports while it goes step by step (see ProcedureRunning).
public enum ProcedureEvent: Sendable, Equatable {
    /// Step `index` (0-based, in the definition's order) began; `detail` is its argument with the
    /// inputs and dates filled in ("notes/*.md", "報告-2026-09.md"), what the screen shows for it.
    case stepStarted(Int, detail: String)
    /// Something to show for the step while it runs ("3 / 8 · 売上-08.md").
    case progress(Int, String)
    case stepFinished(Int, seconds: Double)
    /// The run is complete; the stream ends after this.
    case finished(ProcedureResult)
}
