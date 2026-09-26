import SwiftUI

/// An answer laid out as Markdown: paragraphs, headings, lists, quotes, code, rules and tables.
struct MarkdownView: View {
    let text: String
    /// Adds a caret after the last line while the text is still being written.
    var isStreaming = false

    static let bodyFont = Font.system(size: 14)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(blocks) { block in
                switch block.kind {
                case .paragraph(let text):
                    paragraph(text)
                case .heading(let level, let text):
                    Text(text).font(Self.headingFont(level)).padding(.top, 4)
                case .listItem(let marker, let depth, let text):
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(marker).font(Self.bodyFont).foregroundStyle(.secondary).frame(minWidth: 16, alignment: .trailing)
                        paragraph(text)
                    }
                    .padding(.leading, CGFloat(depth) * 20)
                case .quote(let text):
                    HStack(alignment: .top, spacing: 10) {
                        RoundedRectangle(cornerRadius: 2).fill(Theme.hairline).frame(width: 3)
                        paragraph(text).foregroundStyle(.secondary)
                    }
                case .code(let language, let code):
                    MarkdownCodeBlockView(language: language, code: code, isStreaming: isStreaming)
                case .rule:
                    Divider()
                case .table(let header, let rows):
                    MarkdownTableView(header: header, rows: rows)
                }
            }
        }
    }

    private var blocks: [MarkdownBlock] {
        let blocks = MarkdownParser.blocks(from: text)
        return isStreaming ? Self.withCaret(blocks) : blocks
    }

    private func paragraph(_ text: AttributedString) -> some View {
        Text(text).font(Self.bodyFont).lineSpacing(3).modifier(SelectableWhenSettled(isStreaming: isStreaming))
    }

    private static func headingFont(_ level: Int) -> Font {
        switch level {
        case 1: .system(size: 20, weight: .bold)
        case 2: .system(size: 17, weight: .semibold)
        default: .system(size: 15, weight: .semibold)
        }
    }

    /// The caret at the end of the last line of text (its own line after a table or code).
    nonisolated static func withCaret(_ blocks: [MarkdownBlock]) -> [MarkdownBlock] {
        var caret = AttributedString("▍")
        caret.foregroundColor = .accentColor
        let lastWithCaret: MarkdownBlock.Kind? =
            switch blocks.last?.kind {
            case .paragraph(let text)?: .paragraph(text + caret)
            case .heading(let level, let text)?: .heading(level: level, text + caret)
            case .listItem(let marker, let depth, let text)?: .listItem(marker: marker, depth: depth, text + caret)
            case .quote(let text)?: .quote(text + caret)
            default: nil
            }
        var blocks = blocks
        if let lastWithCaret {
            blocks[blocks.count - 1] = MarkdownBlock(id: blocks.count - 1, kind: lastWithCaret)
        } else {
            blocks.append(MarkdownBlock(id: blocks.count, kind: .paragraph(caret)))
        }
        return blocks
    }
}
