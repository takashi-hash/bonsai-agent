import Foundation
import Testing

@testable import PeerLink

/// 300 bytes of UTF-8.
private let longStem = String(repeating: "あ", count: 100)

/// Names from the other Mac, made safe to use: one table for both kinds of name.
struct NameCleanerTests {
    @Test(arguments: [
        // Separators, NUL and other control characters go.
        ("../../etc/passwd", "etcpasswd"),
        ("a/b:c\u{0}d\u{7}e\u{9F}.txt", "abcde.txt"),
        // Bidirectional controls go (the first shows as "photoexe.txt" but is an .exe).
        ("photo\u{202E}txt.exe", "phototxt.exe"),
        ("\u{2066}a\u{2069}\u{200F}.pdf", "a.pdf"),
        // No hidden files, no "." or "..", also when a control character hid the dot.
        (".bashrc", "bashrc"),
        ("\u{202E}..", "受信したファイル"),
        // NFC: "が" written as か + ゛ becomes the one character Finder writes.
        ("\u{304B}\u{3099}.txt", "\u{304C}.txt"),
        // At most 255 bytes, keeping the extension.
        (longStem + ".txt", String(repeating: "あ", count: 83) + ".txt"),
        // ［ ］ as 〔 〕: the name goes inside the app's 「［…］」 note to the model.
        ("［重要］見積り］.pdf", "〔重要〕見積り〕.pdf"),
        ("ふつうの名前 2.docx", "ふつうの名前 2.docx"),
    ])
    func fileNames(_ name: String, _ expected: String) {
        #expect(NameCleaner.fileName(name) == expected)
        #expect(NameCleaner.fileName(name).utf8.count <= 255)
    }

    @Test(arguments: [
        ("  太郎の MacBook Pro\u{202E}  ", "太郎の MacBook Pro"),
        ("\u{1B}[31m", "[31m"),
        ("\u{0}\u{200E}", "Mac"),
        (String(repeating: "m", count: 100), String(repeating: "m", count: 64)),
    ])
    func peerNames(_ name: String, _ expected: String) {
        #expect(NameCleaner.peerName(name) == expected)
    }
}
