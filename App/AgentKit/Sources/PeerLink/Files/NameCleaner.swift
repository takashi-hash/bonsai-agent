import Foundation
import ToolKit

/// Makes names that came from the other Mac safe to use here: the names of the files it sends, and
/// its own name for the screen. Both lose control characters and bidirectional controls (which can
/// make "txt.exe" read as "exe.txt") and are normalized to NFC (the form Finder writes, so "が" is
/// one name, not two).
public enum NameCleaner {
    /// A received file's name: also without `/` and `:`, without leading dots (no hidden files, no
    /// "." or ".."), with ［ ］ as 〔 〕 (NoteBrackets: the app names the file to the model inside a
    /// 「［…］」 note, which the name must not close; changed on disk too, so that path is the file's),
    /// and at most 255 bytes of UTF-8 (`capped`). Public for the evaluation, whose scenarios may name
    /// only files the app would keep under the same name (EvalKit's ScenarioLoader).
    public static func fileName(_ name: String) -> String {
        let cleaned = NoteBrackets.escaped(String(cleaned(name, alsoRemoving: ["/", ":"]).drop { $0 == "." }))
        return cleaned.isEmpty ? "受信したファイル" : capped(cleaned)
    }

    /// `name` with `tag` before its extension (" 2" makes "name 2.ext"), in at most 255 bytes of
    /// UTF-8: shortened before the tag, by whole characters. The extension is kept only when it is
    /// at most 16 bytes; a longer one is cut like the rest of the name, so the tag and the extension
    /// always fit.
    static func capped(_ name: String, tag: String = "") -> String {
        let pathExtension = (name as NSString).pathExtension
        let ending = pathExtension.isEmpty || pathExtension.utf8.count > 16 ? "" : "." + pathExtension
        var stem = String(name.unicodeScalars.dropLast(ending.unicodeScalars.count))
        while !stem.isEmpty, stem.utf8.count + tag.utf8.count + ending.utf8.count > 255 { stem.removeLast() }
        return stem + tag + ending
    }

    /// The other Mac's name: also trimmed and at most 64 characters.
    static func peerName(_ name: String) -> String {
        let cleaned = String(cleaned(name, alsoRemoving: []).trimmingCharacters(in: .whitespaces).prefix(64))
        return cleaned.isEmpty ? "Mac" : cleaned
    }

    /// Left-to-right and right-to-left marks, embeddings, overrides and isolates, and the Arabic letter mark.
    private static let bidirectionalControls: Set<UInt32> = [
        0x061C, 0x200E, 0x200F, 0x202A, 0x202B, 0x202C, 0x202D, 0x202E, 0x2066, 0x2067, 0x2068, 0x2069,
    ]

    /// Without control characters (NUL among them), bidirectional controls and `extra`, then in NFC
    /// (after the removal, so marks that end up next to their letter combine).
    private static func cleaned(_ text: String, alsoRemoving extra: Set<Unicode.Scalar>) -> String {
        var kept = String.UnicodeScalarView()
        kept.append(
            contentsOf: text.unicodeScalars.filter {
                $0.properties.generalCategory != .control && !bidirectionalControls.contains($0.value) && !extra.contains($0)
            })
        return String(kept).precomposedStringWithCanonicalMapping
    }
}
