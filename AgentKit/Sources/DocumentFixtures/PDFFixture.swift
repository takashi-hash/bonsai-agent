import CoreText
import Foundation

/// A one-page PDF with one text line per line, drawn with Core Text so PDFKit can extract it again.
enum PDFFixture {
    static func write(lines: [String], to url: URL) throws {
        var box = CGRect(x: 0, y: 0, width: 595, height: 842)
        guard let context = CGContext(url as CFURL, mediaBox: &box, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        context.beginPDFPage(nil)
        for (index, line) in lines.enumerated() {
            context.textPosition = CGPoint(x: 50, y: 780 - CGFloat(index) * 22)
            CTLineDraw(CTLineCreateWithAttributedString(DocumentFixtures.attributed(line, size: 14)), context)
        }
        context.endPDFPage()
        context.closePDF()
    }
}
