import Foundation

/// Where a program named in a definition file (a command-line tool, an MCP server) is: written with
/// a "/" it is taken as it is, a leading "~/" standing for the home folder; a bare name is looked
/// for on the app's PATH and then in the usual folders (an app launched from the Finder has a short
/// PATH without Homebrew). Never through a shell.
public enum ProgramPath {
    static let usualFolders = ["/usr/bin", "/bin", "/usr/sbin", "/sbin", "/opt/homebrew/bin", "/usr/local/bin"]

    /// The program's full path, or nil when no such file exists.
    public static func locate(_ program: String, home: URL = .homeDirectory) -> URL? {
        if program.contains("/") {
            let url = URL(fileURLWithPath: expandingHome(program, home: home))
            return FileManager.default.isExecutableFile(atPath: url.path) ? url : nil
        }
        let onPath = (ProcessInfo.processInfo.environment["PATH"] ?? "").split(separator: ":").map(String.init)
        for folder in onPath + usualFolders where !folder.isEmpty {
            let url = URL(fileURLWithPath: folder).appending(path: program)
            if FileManager.default.isExecutableFile(atPath: url.path) { return url }
        }
        return nil
    }

    /// A command line from a definition file, ready to run: its program found (nil when it is
    /// not), and its arguments with "~/" expanded. Never through a shell.
    public static func resolve(_ command: [String], home: URL = .homeDirectory) -> (program: URL, arguments: [String])? {
        guard let first = command.first, let program = locate(first, home: home) else { return nil }
        return (program, command.dropFirst().map { expandingHome($0, home: home) })
    }

    /// "~/x" → "/Users/name/x"; anything else as it is.
    public static func expandingHome(_ word: String, home: URL = .homeDirectory) -> String {
        guard word == "~" || word.hasPrefix("~/") else { return word }
        return home.path + String(word.dropFirst())
    }
}
