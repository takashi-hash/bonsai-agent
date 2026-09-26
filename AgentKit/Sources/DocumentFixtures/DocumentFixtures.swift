import AppKit
import Foundation

/// Writes sample documents with known content, so unit tests and agent evals can check that each
/// format is read correctly (web pages are served by FixtureWebServer). This type only picks the
/// writer for a format.
public enum DocumentFixtures {
    public enum Format: String, Codable, Sendable, CaseIterable {
        case text
        case docx
        case rtf
        case pdf
        case png
    }

    public static func write(_ text: String, as format: Format, to url: URL) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let lines = text.components(separatedBy: "\n")
        switch format {
        case .text: try Data(text.utf8).write(to: url)
        case .docx: try RichTextFixture.data(text, type: .officeOpenXML).write(to: url)
        case .rtf: try RichTextFixture.data(text, type: .rtf).write(to: url)
        case .pdf: try PDFFixture.write(lines: lines, to: url)
        case .png: try ImageFixture.write(lines: lines, to: url)
        }
    }

    /// Black system-font text, shared by the writers.
    static func attributed(_ text: String, size: CGFloat) -> NSAttributedString {
        NSAttributedString(
            string: text,
            attributes: [.font: NSFont.systemFont(ofSize: size), .foregroundColor: NSColor.black])
    }
}
