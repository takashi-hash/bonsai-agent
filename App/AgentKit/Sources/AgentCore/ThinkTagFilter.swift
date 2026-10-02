/// Takes the model's thinking marks out of the answer as it streams: anything between `<think>`
/// and `</think>`, and a lone `</think>` (with thinking off the model still writes one now and
/// then). A mark can arrive split over pieces, so the end of a piece that could start one is held
/// back until the next piece.
struct ThinkTagFilter {
    static let open = "<think>"
    static let close = "</think>"

    private var inside = false
    private var pending = ""

    /// The text of `piece` that is part of the answer.
    mutating func feed(_ piece: String) -> String {
        pending += piece
        var shown = ""
        while true {
            if inside {
                guard let end = pending.range(of: Self.close) else {
                    pending = String(pending.suffix(Self.close.count - 1))
                    return shown
                }
                pending = String(pending[end.upperBound...])
                inside = false
            } else if let mark = [Self.open, Self.close].compactMap({ pending.range(of: $0) }).min(by: { $0.lowerBound < $1.lowerBound }) {
                shown += pending[..<mark.lowerBound]
                inside = pending[mark] == Self.open
                pending = String(pending[mark.upperBound...])
            } else {
                let held = Self.heldBack(pending)
                shown += pending.dropLast(held)
                pending = String(pending.suffix(held))
                return shown
            }
        }
    }

    /// What is still held back when the answer ends (thinking left open is dropped).
    mutating func finish() -> String {
        defer { pending = "" }
        return inside ? "" : pending
    }

    /// How many characters at the end could be the start of a mark.
    private static func heldBack(_ text: String) -> Int {
        for length in stride(from: min(close.count - 1, text.count), through: 1, by: -1) {
            let tail = text.suffix(length)
            if open.hasPrefix(tail) || close.hasPrefix(tail) { return length }
        }
        return 0
    }
}
