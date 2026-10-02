import Foundation

/// How the graders compare text: whitespace removed and case ignored, so "5 名" (as PDF text comes
/// out) matches "5名".
enum TextMatch {
    static func normalized(_ text: String) -> String {
        text.lowercased().filter { !$0.isWhitespace }
    }

    static func contains(_ text: String, _ phrase: String) -> Bool {
        normalized(text).contains(normalized(phrase))
    }

    /// One line of at most 120 characters, for check details.
    static func excerpt(_ text: String) -> String {
        let line = text.replacingOccurrences(of: "\n", with: " ")
        return line.count > 120 ? String(line.prefix(120)) + "…" : line
    }
}
