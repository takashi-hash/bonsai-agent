import FileTools
import Foundation
import ToolKit

/// The files a task for another Mac names (ask_agent): each path in it that is an existing file
/// inside the working folders goes along, under its name in the text the other Mac gets (MacTask,
/// the rule the person's "@mac:…" follows too). Only what the working folders hold leaves this Mac:
/// the path of an existing file anywhere else stays in the text, its file does not go, and the
/// tool's result says so. A path is read as the tools read it (relative to the main working folder,
/// ~/…, or absolute) from the text between quotes or 「」『』, or from a word between spaces (or 、
/// 。，) with the brackets and punctuation around it taken off; one run into other words
/// ("売上.xlsxを") is not found.
struct TaskFiles {
    /// What goes to the other Mac.
    let task: MacTask
    /// The paths of existing files outside the working folders, as the task writes them.
    let outside: [String]

    /// - limit: the most files one request carries.
    static func find(in task: String, workspace: FileWorkspace, limit: Int) async -> TaskFiles {
        let names = await workspace.names()
        let folders = await workspace.access.workingFolders()
        var inside: [(written: String, file: URL)] = []
        var outside: [String] = []
        for written in candidates(in: task) {
            var isFolder: ObjCBool = false
            guard FileManager.default.fileExists(atPath: names.url(written).path, isDirectory: &isFolder), !isFolder.boolValue else { continue }
            // Read as the tools read it: in reach, and through no symbolic link.
            if let file = try? await workspace.readable(written), folders.contains(where: file.isWithin) {
                inside.append((written, file))
            } else {
                outside.append(written)
            }
        }
        return TaskFiles(task: MacTask(task, naming: inside, limit: limit), outside: outside)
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
        for var word in task.split(whereSeparator: { $0.isWhitespace || listing.contains($0) }) {
            while let first = word.first, opening.contains(first) { word.removeFirst() }
            while let last = word.last, closing.contains(last) { word.removeLast() }
            found.append(String(word))
        }
        var seen: Set<String> = []
        return found.filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    /// What lists words in Japanese: "売上.xlsx、予算.csv".
    private static let listing: Set<Character> = ["、", "。", "，"]
    private static let opening: Set<Character> = ["\"", "'", "`", "「", "『", "（", "(", "【", "[", "<"]
    private static let closing: Set<Character> = ["\"", "'", "`", "」", "』", "）", ")", "】", "]", ">", ",", ".", ":", ";", "!", "?", "！", "？"]
}
