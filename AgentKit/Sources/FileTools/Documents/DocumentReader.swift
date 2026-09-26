import AppKit
import PDFKit

/// Reads any supported file as text: plain text, Word/RTF/ODT/HTML, PDF, and images (via OCR).
public enum DocumentReader {
    public static func read(_ url: URL) async throws -> String {
        switch DocumentKind(url) {
        case .plainText:
            return try TextFile.read(url).text
        case .richText(let type):
            // AppKit's HTML importer must run on the main thread; the others are cheap there too.
            return try await MainActor.run {
                try NSAttributedString(url: url, options: [.documentType: type], documentAttributes: nil).string
            }
        case .pdf:
            guard let document = PDFDocument(url: url) else {
                throw FileToolError.cannotDecode(url.lastPathComponent)
            }
            return document.string ?? ""
        case .image:
            return try await ImageTextRecognizer.text(in: url)
        case .unsupported(let hint):
            throw FileToolError.unsupportedFormat(url.lastPathComponent, hint: hint)
        }
    }
}
