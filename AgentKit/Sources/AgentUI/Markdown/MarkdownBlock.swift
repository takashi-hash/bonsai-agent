import Foundation

/// One block of an answer, as the chat lays it out: a paragraph, a heading, one item of a list,
/// a quote, a code block, a rule or a table. The text keeps its inline styling (bold, code, links)
/// as `AttributedString` attributes, which `Text` renders.
struct MarkdownBlock: Identifiable, Equatable {
    enum Kind: Equatable {
        case paragraph(AttributedString)
        case heading(level: Int, AttributedString)
        /// - marker: "•", "3." or "" for a later paragraph of the same item.
        /// - depth: 0 for a top-level list.
        case listItem(marker: String, depth: Int, AttributedString)
        case quote(AttributedString)
        case code(language: String?, String)
        case rule
        case table(header: [AttributedString], rows: [[AttributedString]])
    }

    /// The block's position in the answer.
    let id: Int
    let kind: Kind
}
