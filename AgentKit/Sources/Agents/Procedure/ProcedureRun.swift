import Darwin
import FileTools
import Foundation
import ToolKit

/// One run's state between steps, and what each kind of step does to it. The model is asked
/// through `ask` (a short conversation of its own each time); files go through the workspace as a
/// tool's would, so access is checked the same way and the written file can be taken back. The
/// steps come in an order the parser allows (集める first, a model step before 書き出す, 書き出す
/// before 検査する), so what a step takes from an earlier one is there.
struct ProcedureRun {
    /// A document longer than this goes to the model cut, with a note: one ask should stay short
    /// (6,000 characters of Japanese is about as many tokens, a minute of reading at 110 tokens/s;
    /// 20,000 was three minutes per ask), and the model should know it saw only the start.
    static let textLimit = 6_000

    let ask: @Sendable (String) async throws -> String
    let workspace: FileWorkspace
    /// What 集める found, in name order.
    private(set) var files: [URL] = []
    /// One answer per collected file, from 各ファイルに頼む.
    private(set) var answers: [(name: String, answer: String)] = []
    /// What the model wrote last; 書き出す writes it.
    private(set) var lastText: String?
    /// The file 書き出す made: its path as the model reads it, and where it is.
    private(set) var written: (path: String, url: URL)?

    init(ask: @escaping @Sendable (String) async throws -> String, workspace: FileWorkspace) {
        self.ask = ask
        self.workspace = workspace
    }

    /// The written files, as the model reads their paths.
    var outputs: [String] {
        written.map { [$0.path] } ?? []
    }

    // MARK: Steps

    /// - progress: what to show while the step runs.
    mutating func collect(_ pattern: String, progress: (String) -> Void) async throws {
        var (folder, name) = Self.split(pattern)
        // A folder named as it is ("reports") means every file in it.
        if !name.contains("*"), let url = try? await workspace.readable(pattern),
            (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
        {
            (folder, name) = (pattern, "*")
        }
        let folderURL = try await workspace.readable(folder)
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey]
        let found = (try? FileManager.default.contentsOfDirectory(
            at: folderURL, includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles])) ?? []
        // Links are never followed (see FileAccess). The case does not matter, as it does not on the Mac's disks.
        files = found.filter { url in
            let values = try? url.resourceValues(forKeys: keys)
            return values?.isRegularFile == true && values?.isSymbolicLink != true
                && fnmatch(name, url.lastPathComponent, FNM_CASEFOLD) == 0
        }.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        guard !files.isEmpty else { throw ProcedureError.noFiles(pattern) }
        progress("\(files.count) 件")
    }

    mutating func askEachFile(_ request: String, progress: (String) -> Void) async throws {
        answers = []
        for (index, file) in files.enumerated() {
            try Task.checkCancellation()
            progress("\(index + 1) / \(files.count) · \(file.lastPathComponent)")
            let message = "次の文書「\(file.lastPathComponent)」について答えて。\n\n\(try await Self.text(of: file))\n\n\(request)"
            answers.append((file.lastPathComponent, try await ask(message)))
        }
        lastText = Self.sections(answers)
    }

    mutating func combine(_ request: String) async throws {
        var sections = answers
        if sections.isEmpty {
            for file in files {
                try Task.checkCancellation()
                sections.append((file.lastPathComponent, try await Self.text(of: file)))
            }
        }
        lastText = try await ask("\(request)\n\n\(Self.sections(sections))")
    }

    /// Through create_file, so the change is recorded (the chat's 元に戻す) and .docx is written as
    /// Word. The tool never overwrites; a file already at the path is the one failure the person
    /// can expect (the same output name in the same month), so it is told what to do.
    mutating func write(_ path: String) async throws {
        guard let lastText else { throw ProcedureError.stepFailed(title: "書き出す", message: "書く内容がありません（先に「まとめる」か「各ファイルに頼む」）") }
        let arguments = ToolArguments(["path": .string(path), "text": .string(lastText)])
        do {
            _ = try await CreateFileTool(workspace: workspace).call(arguments)
        } catch FileToolError.alreadyExists(let shown, _) {
            throw ProcedureError.stepFailed(
                title: "書き出す", message: "\(shown) は既にあります。出力の名前を変えるか、ファイルをどけてください")
        } catch {
            throw ProcedureError.stepFailed(title: "書き出す", message: "\(error)")
        }
        let url = try await workspace.readable(path)
        written = (await workspace.shown(url), url)
    }

    func check(_ contains: [String]) async throws {
        guard let written else { throw ProcedureError.stepFailed(title: "検査する", message: "検査するファイルがありません（先に「書き出す」）") }
        let text = try await DocumentReader.read(written.url)
        let missing = contains.filter { !text.contains($0) }
        guard missing.isEmpty else { throw ProcedureError.checkFailed(missing: missing) }
    }

    // MARK: Helpers

    /// "reports/*.md" → the folder as the model writes paths ("" is the main working folder) and the name pattern.
    private static func split(_ pattern: String) -> (folder: String, name: String) {
        guard let slash = pattern.lastIndex(of: "/") else { return ("", pattern) }
        let name = String(pattern[pattern.index(after: slash)...])
        return (String(pattern[..<slash]), name.isEmpty ? "*" : name)
    }

    /// The document's text, cut at `textLimit` with a note.
    private static func text(of file: URL) async throws -> String {
        let text = try await DocumentReader.read(file)
        guard text.count > textLimit else { return text }
        return String(text.prefix(textLimit)) + "\n…（長いので、先頭の \(textLimit) 文字だけ）"
    }

    /// One "## name" block per file, a blank line between: the form the model reads the answers
    /// (or the files) in, and the form 書き出す writes when no まとめる step follows.
    private static func sections(_ items: [(name: String, answer: String)]) -> String {
        items.map { "## \($0.name)\n\($0.answer)" }.joined(separator: "\n\n")
    }
}
