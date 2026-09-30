import Foundation
import Testing

@testable import AgentUI

/// While an answer is written, the caret sits at the end of the last line of text, or on a line
/// of its own after code or a table.
struct MarkdownCaretTests {
    static func text(_ block: MarkdownBlock?) -> String? {
        if case .paragraph(let text)? = block?.kind { String(text.characters) } else { nil }
    }

    @Test func joinsTheLastLineOfTextOrStandsAloneAfterCode() {
        let text = MarkdownCaret.adding(to: MarkdownParser.blocks(from: "書いている途中"))
        let code = MarkdownCaret.adding(to: MarkdownParser.blocks(from: "```\nx\n```"))

        #expect(text.count == 1)
        #expect(Self.text(text.last) == "書いている途中▍")
        #expect(code.count == 2)
        #expect(Self.text(code.last) == "▍")
    }
}
