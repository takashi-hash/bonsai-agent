import AppKit

/// Writes new text in the format the extension asks for: text formats, Word, RTF, ODT.
enum DocumentWriter {
    static func write(_ text: String, to url: URL) async throws {
        switch DocumentKind(url) {
        case .plainText:
            try TextFile(text: text, encoding: .utf8).write(to: url)
        case .richText(let type) where type != .html:
            let data = try await MainActor.run {
                let document = NSAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: 12)])
                return try document.data(
                    from: NSRange(location: 0, length: document.length), documentAttributes: [.documentType: type])
            }
            try data.write(to: url, options: .atomic)
        default:
            throw FileToolError.unsupportedFormat(
                url.lastPathComponent, hint: "作れるのはテキスト・Markdown・CSV・JSON・Word・RTF です")
        }
    }
}
