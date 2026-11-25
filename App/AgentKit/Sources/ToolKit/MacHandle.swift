import Foundation

/// How a paired Mac is named, by the person in the composer ("@mac:Studio 資料をまとめて") and by
/// the agent in ask_agent's menu: "mac:" and the Mac's name as one word. An agent's name is
/// lowercase letters, digits and "-" only, so a handle, with its ":", is never one. The handle is
/// model-visible text (ask_agent's menu, its results and errors) made from the name the other Mac
/// gave, so it holds no control character, "<" or ">" (they could spell a template token such as
/// <|im_end|>), and its ［ ］ are 〔 〕 (they could close one of the app's notes). One rule for the app,
/// the evals' scripted Macs and the measured start, so all of them name a Mac alike.
public enum MacHandle {
    public static let prefix = "mac:"

    /// The handle of each Mac called `names`, in the order they were paired: runs of spaces (and line
    /// breaks) become "-", an empty name is "Mac", and a handle taken already (case does not matter)
    /// gets "-2", "-3", ….
    public static func handles(for names: [String]) -> [String] {
        var taken: Set<String> = []
        return names.map { name in
            let base = prefix + word(name)
            var handle = base
            var number = 2
            while taken.contains(handle.lowercased()) {
                handle = "\(base)-\(number)"
                number += 1
            }
            taken.insert(handle.lowercased())
            return handle
        }
    }

    /// The name as one word, in NFC: control characters, "<" and ">" go, ［ ］ become 〔 〕.
    private static func word(_ name: String) -> String {
        let kept = String(String.UnicodeScalarView(name.precomposedStringWithCanonicalMapping.unicodeScalars.filter {
            (!CharacterSet.controlCharacters.contains($0) || CharacterSet.whitespacesAndNewlines.contains($0)) && $0 != "<" && $0 != ">"
        }))
        let word = NoteBrackets.escaped(kept).split(whereSeparator: \.isWhitespace).joined(separator: "-")
        return word.isEmpty ? "Mac" : word
    }
}
