import SwiftUI

/// The caret shown while an answer is being written: at the end of the last line of text, or on a
/// line of its own after a table or code.
enum MarkdownCaret {
    static func adding(to blocks: [MarkdownBlock]) -> [MarkdownBlock] {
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
