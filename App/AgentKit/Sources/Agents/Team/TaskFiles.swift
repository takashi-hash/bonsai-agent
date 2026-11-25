import FileTools
import Foundation
import ToolKit

/// The files a task for another Mac names (ask_agent): each path in it that is an existing file
/// inside the working folders goes along, under its name in the text the other Mac gets (MacTask,
/// the rule the person's "@mac:…" follows too). Only what the working folders hold leaves this Mac,
/// never through a symbolic link (FileWorkspace.fileToSend): the path of an existing file anywhere
/// else stays in the text, its file does not go, and the tool's result says so and why. A path is
/// read as the tools read it (relative to the main working folder, ~/…, or absolute) from the text
/// between quotes or 「」『』, or from a word between spaces (or 、。，, or full-width brackets
/// （）［］【】) with the brackets and punctuation around it taken off; one run into other words
/// ("売上.xlsxを") is not found.
struct TaskFiles {
    /// What goes to the other Mac.
    let task: MacTask
    /// The paths of existing files outside the working folders, as the task writes them.
    let outside: [String]
    /// The paths of existing files reached through a symbolic link, as the task writes them.
    let throughLinks: [String]

    /// - limit: the most files one request carries.
    static func find(in task: String, workspace: FileWorkspace, limit: Int) async -> TaskFiles {
        var inside: [(written: String, file: URL)] = []
        var outside: [String] = []
        var throughLinks: [String] = []
        for written in candidates(in: task) {
            do {
                if let file = try await workspace.fileToSend(written) { inside.append((written, file)) }
            } catch FileToolError.symbolicLink {
                throughLinks.append(written)
            } catch {
                outside.append(written)
            }
        }
        return TaskFiles(task: MacTask(task, naming: inside, limit: limit), outside: outside, throughLinks: throughLinks)
    }

    /// Every text that may be a path, each once: what stands between a pair of quotes, then each
    /// word without the brackets and punctuation around it.
    private static func candidates(in task: String) -> [String] {
        var found: [String] = []
        for (open, close) in [("\"", "\""), ("「", "」"), ("『", "』"), ("`", "`")] {
            var rest = task[...]
            while let start = rest.range(of: open), let end = rest[start.upperBound...].range(of: close) {
                found.append(String(rest[start.upperBound..<end.lowerBound]))
                rest = rest[end.upperBound...]
            }
        }
        for var word in task.split(whereSeparator: { $0.isWhitespace || separators.contains($0) }) {
            while let first = word.first, opening.contains(first) { word.removeFirst() }
            while let last = word.last, closing.contains(last) { word.removeLast() }
            found.append(String(word))
        }
        var seen: Set<String> = []
        return found.filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    /// What stands between words besides spaces: what lists them in Japanese ("売上.xlsx、予算.csv"),
    /// and full-width brackets, which set a path off inside a phrase ("見積（~/見積.txt）の内容").
    private static let separators: Set<Character> = ["、", "。", "，", "（", "）", "［", "］", "【", "】"]
    private static let opening: Set<Character> = ["\"", "'", "`", "「", "『", "(", "[", "<"]
    private static let closing: Set<Character> = ["\"", "'", "`", "」", "』", ")", "]", ">", ",", ".", ":", ";", "!", "?", "！", "？"]
}
