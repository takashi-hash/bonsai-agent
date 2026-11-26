import Foundation

/// Turns the model's Markdown into blocks the chat lays out (MarkdownBlock). Foundation parses the
/// text and records the block structure in `presentationIntent` (innermost part first); this reads
/// that structure back. Works on unfinished text too, so an answer is laid out while it is written.
enum MarkdownParser {
    static func blocks(from markdown: String) -> [MarkdownBlock] {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .full, failurePolicy: .returnPartiallyParsedIfPossible)
        guard let text = try? AttributedString(markdown: withHardBreaks(withLiteralTildes(markdown)), options: options) else {
            return [MarkdownBlock(id: 0, kind: .paragraph(AttributedString(markdown)))]
        }
        var blocks: [MarkdownBlock] = []
        var table: PartialTable?
        var seenListItems: Set<Int> = []
        func add(_ kind: MarkdownBlock.Kind) {
            blocks.append(MarkdownBlock(id: blocks.count, kind: kind))
        }
        func flushTable() {
            if let done = table { add(done.block) }
            table = nil
        }

        for segment in segments(of: text) {
            let components = segment.components
            if case .tableCell? = components.first?.kind {
                let tableID = components.first { if case .table = $0.kind { true } else { false } }?.identity ?? 0
                if table?.id != tableID {
                    flushTable()
                    table = PartialTable(id: tableID)
                }
                table?.add(segment.text, components: components)
                continue
            }
            flushTable()
            switch components.first?.kind {
            case .header(let level)?:
                add(.heading(level: level, segment.text))
            case .codeBlock(let language)?:
                var code = String(segment.text.characters)
                while code.hasSuffix("\n") { code.removeLast() }
                add(.code(language: language, code))
            case .thematicBreak?:
                add(.rule)
            default:
                guard !segment.text.characters.allSatisfy(\.isWhitespace) else { continue }
                if let item = listItem(in: components, seen: &seenListItems) {
                    add(.listItem(marker: item.marker, depth: item.depth, segment.text))
                } else if components.contains(where: { if case .blockQuote = $0.kind { true } else { false } }) {
                    add(.quote(segment.text))
                } else {
                    add(.paragraph(segment.text))
                }
            }
        }
        flushTable()
        return blocks
    }

    /// The runs of `text` joined per block (a block's bold and plain parts are separate runs).
    private struct Segment {
        let components: [PresentationIntent.IntentType]
        var text: AttributedString
    }

    private static func segments(of text: AttributedString) -> [Segment] {
        var segments: [Segment] = []
        for run in text.runs {
            let components = run.presentationIntent?.components ?? []
            var piece = AttributedString(text[run.range])
            piece.presentationIntent = nil
            if let last = segments.indices.last, let block = components.first,
                segments[last].components.first?.identity == block.identity
            {
                segments[last].text += piece
            } else {
                segments.append(Segment(components: components, text: piece))
            }
        }
        return segments
    }

    /// The list item the block is in, if any: its marker (only for the item's first block) and depth.
    private static func listItem(
        in components: [PresentationIntent.IntentType], seen: inout Set<Int>
    ) -> (marker: String, depth: Int)? {
        let items = components.indices.filter { if case .listItem = components[$0].kind { true } else { false } }
        guard let innermost = items.first, case .listItem(let ordinal) = components[innermost].kind else { return nil }
        var ordered = false
        if innermost + 1 < components.count, case .orderedList = components[innermost + 1].kind { ordered = true }
        let marker = seen.insert(components[innermost].identity).inserted ? (ordered ? "\(ordinal)." : "•") : ""
        return (marker, items.count - 1)
    }

    /// A table while its cells come in.
    private struct PartialTable {
        let id: Int
        var header: [AttributedString] = []
        var rows: [Int: [AttributedString]] = [:]

        mutating func add(_ cell: AttributedString, components: [PresentationIntent.IntentType]) {
            if components.contains(where: { if case .tableHeaderRow = $0.kind { true } else { false } }) {
                header.append(cell)
            } else if let row = components.lazy.compactMap({ if case .tableRow(let index) = $0.kind { index } else { nil } }).first {
                rows[row, default: []].append(cell)
            }
        }

        var block: MarkdownBlock.Kind {
            .table(header: header, rows: rows.keys.sorted().map { rows[$0]! })
        }
    }

    /// Marks a line break between two plain lines as a hard break (two trailing spaces), so the
    /// model's line breaks survive; CommonMark would join the lines. Lines that start or end a block
    /// (list items, headings, quotes, table rows, fences) are left alone.
    /// The text with every "~" outside code written "\~", so it stays a character. Foundation reads
    /// "~text~" as strikethrough, which eats the tildes of paths ("~/Documents/a.txt と ~/b.txt")
    /// and strikes out the text between them; answers hold paths far more often than strikethrough.
    /// Code (fenced blocks and `spans`) shows a backslash as it is, so it is left alone.
    static func withLiteralTildes(_ markdown: String) -> String {
        var inFence = false
        return markdown.components(separatedBy: "\n").map { line in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                inFence.toggle()
                return line
            }
            return inFence ? line : escapingTildesOutsideCodeSpans(line)
        }.joined(separator: "\n")
    }

    /// `line` with its "~" escaped except inside a code span (between backtick runs of the same
    /// length, as CommonMark pairs them).
    private static func escapingTildesOutsideCodeSpans(_ line: String) -> String {
        var result = ""
        var openingTicks = 0
        var index = line.startIndex
        while index < line.endIndex {
            if line[index] == "`" {
                let end = line[index...].firstIndex { $0 != "`" } ?? line.endIndex
                let ticks = line.distance(from: index, to: end)
                if openingTicks == 0 { openingTicks = ticks } else if ticks == openingTicks { openingTicks = 0 }
                result += line[index..<end]
                index = end
                continue
            }
            result += line[index] == "~" && openingTicks == 0 ? "\\~" : String(line[index])
            index = line.index(after: index)
        }
        return result
    }

    static func withHardBreaks(_ markdown: String) -> String {
        var lines = markdown.components(separatedBy: "\n")
        var inFence = false
        for index in lines.indices.dropLast() {
            if lines[index].trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                inFence.toggle()
                continue
            }
            guard !inFence, isPlainLine(lines[index]), isPlainLine(lines[index + 1]) else { continue }
            lines[index] += "  "
        }
        return lines.joined(separator: "\n")
    }

    private static func isPlainLine(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard let first = trimmed.first else { return false }
        if ["- ", "* ", "+ ", "#", ">", "|", "```", "~~~"].contains(where: trimmed.hasPrefix) { return false }
        if trimmed.hasSuffix("|") || trimmed.allSatisfy({ "-*_".contains($0) }) { return false }
        if first.isNumber, let end = trimmed.firstIndex(where: { !$0.isNumber }), ".)".contains(trimmed[end]),
            trimmed[trimmed.index(after: end)...].hasPrefix(" ")
        {
            return false
        }
        return true
    }
}
