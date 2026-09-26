import AppKit
import CoreText

/// A PNG with large black text on white, so Vision's text recognition reads it reliably.
enum ImageFixture {
    static func write(lines: [String], to url: URL) throws {
        let width = 1400
        let lineHeight = 64
        let height = lineHeight * lines.count + 80
        guard
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw CocoaError(.fileWriteUnknown) }
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        for (index, line) in lines.enumerated() {
            context.textPosition = CGPoint(x: 40, y: height - 70 - index * lineHeight)
            CTLineDraw(CTLineCreateWithAttributedString(DocumentFixtures.attributed(line, size: 40)), context)
        }
        guard let image = context.makeImage(),
            let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
        else { throw CocoaError(.fileWriteUnknown) }
        try png.write(to: url)
    }
}
