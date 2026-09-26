import Foundation

/// A text file's content and the encoding it was stored in, so an edit keeps the encoding
/// (Japanese files are often Shift_JIS).
struct TextFile {
    var text: String
    let encoding: String.Encoding

    static func read(_ url: URL) throws -> TextFile {
        let data = try Data(contentsOf: url)
        guard !data.prefix(8192).contains(0) else {
            throw FileToolError.unsupportedFormat(url.lastPathComponent, hint: "バイナリファイルは読めません")
        }
        for encoding in [String.Encoding.utf8, .shiftJIS, .japaneseEUC] {
            if let text = String(data: data, encoding: encoding) {
                return TextFile(text: text, encoding: encoding)
            }
        }
        throw FileToolError.cannotDecode(url.lastPathComponent)
    }

    func write(to url: URL) throws {
        guard let data = text.data(using: encoding) else {
            throw FileToolError.cannotDecode(url.lastPathComponent)
        }
        try data.write(to: url, options: .atomic)
    }
}
