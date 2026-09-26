import Foundation
import Testing

@testable import AgentUI

/// How an answer's Markdown becomes the blocks the chat lays out.
struct MarkdownParserTests {
    static func plain(_ block: MarkdownBlock) -> String {
        switch block.kind {
        case .paragraph(let text), .quote(let text): String(text.characters)
        case .heading(let level, let text): "h\(level) " + String(text.characters)
        case .listItem(let marker, let depth, let text): "\(depth):\(marker) " + String(text.characters)
        case .code(let language, let code): "code(\(language ?? "-")) " + code
        case .rule: "---"
        case .table(let header, let rows): "table \(header.count)x\(rows.count)"
        }
    }

    /// The model's own line breaks stay; list items get their markers, and only their first line.
    @Test func keepsLineBreaksAndNumbersListItems() {
        let blocks = MarkdownParser.blocks(
            from: "## 結果\n一行目\n二行目\n\n1. 一つ目\n   - 入れ子\n2. 二つ目\n\n> 引用")
        #expect(blocks.map(Self.plain) == ["h2 結果", "一行目\n二行目", "0:1. 一つ目", "1:• 入れ子", "0:2. 二つ目", "引用"])
    }

    @Test func readsTablesAndCode() {
        let blocks = MarkdownParser.blocks(from: "| 列A | 列B |\n|---|---|\n| a1 | b1 |\n| a2 | b2 |\n\n```swift\nlet x = 1\n```\n\n---")
        #expect(blocks.map(Self.plain) == ["table 2x2", "code(swift) let x = 1", "---"])
        guard case .table(let header, let rows) = blocks[0].kind else { return }
        #expect(header.map { String($0.characters) } == ["列A", "列B"])
        #expect(rows.map { $0.map { String($0.characters) } } == [["a1", "b1"], ["a2", "b2"]])
    }

    /// While the answer is written, the caret sits at the end of the last line of text.
    @Test func theCaretJoinsTheLastLine() {
        let blocks = MarkdownView.withCaret(MarkdownParser.blocks(from: "書いている途中"))
        #expect(blocks.map(Self.plain) == ["書いている途中▍"])
        let afterCode = MarkdownView.withCaret(MarkdownParser.blocks(from: "```\nx\n```"))
        #expect(afterCode.map(Self.plain) == ["code(-) x", "▍"])
    }
}
