import AppKit

/// Word (.docx) and RTF documents, written with AppKit's document exporters.
enum RichTextFixture {
    static func data(_ text: String, type: NSAttributedString.DocumentType) throws -> Data {
        let document = DocumentFixtures.attributed(text, size: 12)
        return try document.data(
            from: NSRange(location: 0, length: document.length), documentAttributes: [.documentType: type])
    }
}
