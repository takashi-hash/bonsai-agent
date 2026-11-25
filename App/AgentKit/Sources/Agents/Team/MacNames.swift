import Foundation
import ToolKit

/// How ask_agent finds the Mac the model named. The model writes the handle its menu shows
/// ("mac:MacBook-Air") from the person's words ("MacBook Air にある…"), so the spelling may drift:
/// case does not matter, spaces, "-" and "_" (and runs of them) count as one "-", and both sides are
/// NFC. "mac" alone means the only Mac when exactly one is paired.
enum MacNames {
    static func find(_ name: String, among macs: [AskableMac]) -> AskableMac? {
        let wanted = folded(name)
        if wanted == "mac", macs.count == 1 { return macs[0] }
        return macs.first { folded($0.handle) == wanted }
    }

    private static func folded(_ name: String) -> String {
        var folded = ""
        for character in name.precomposedStringWithCanonicalMapping.lowercased() {
            if character.isWhitespace || character == "-" || character == "_" {
                if folded.last != "-" { folded.append("-") }
            } else {
                folded.append(character)
            }
        }
        return folded
    }
}
