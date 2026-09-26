import Foundation

/// Turns the paths the model writes into URLs, and URLs back into the short paths it reads:
///   notes/a.txt       relative: inside the main working folder
///   ~/Desktop/a.txt   inside the home folder
///   /Volumes/USB/a    absolute
/// Only names: whether a path may be read or changed is decided by `FileAccess`.
public struct PathNames: Sendable {
    /// The home folder (in evals, a stand-in folder).
    public let home: URL
    /// The main working folder, where relative paths start.
    public let main: URL

    public init(home: URL, main: URL) {
        self.home = home.standardizedFileURL.resolvingSymlinksInPath()
        self.main = main.standardizedFileURL.resolvingSymlinksInPath()
    }

    /// `..` is resolved here, so `FileAccess` sees where the path really leads.
    public func url(_ path: String) -> URL {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        let url =
            if trimmed == "~" {
                home
            } else if trimmed.hasPrefix("~/") {
                home.appending(path: String(trimmed.dropFirst(2)))
            } else if trimmed.hasPrefix("/") {
                URL(fileURLWithPath: trimmed)
            } else {
                main.appending(path: trimmed.isEmpty ? "." : trimmed)
            }
        return url.standardizedFileURL
    }

    /// How the model sees a URL: relative inside the main folder ("." for the folder itself),
    /// otherwise as `fromHome` writes it.
    public func shown(_ url: URL) -> String {
        guard let relative = Self.part(of: Self.normalized(url), below: main) else { return fromHome(url) }
        return relative.isEmpty ? "." : relative
    }

    /// ~/… inside the home folder ("~" for the folder itself), the absolute path otherwise.
    public func fromHome(_ url: URL) -> String {
        let url = Self.normalized(url)
        guard let relative = Self.part(of: url, below: home) else { return url.path }
        return relative.isEmpty ? "~" : "~/" + relative
    }

    /// The system spells some folders two ways (/private/var/… and /var/…); this picks one, without
    /// following a link at the end of the path. A file dropped from the Finder can arrive as a file
    /// reference URL (file:///.file/id=…), whose path is the real one.
    static func normalized(_ url: URL) -> URL {
        let url = URL(filePath: url.path).standardizedFileURL
        return url.deletingLastPathComponent().resolvingSymlinksInPath().appending(path: url.lastPathComponent)
    }

    /// The path of `url` below `folder` ("" for the folder itself), or nil when it is not inside.
    static func part(of url: URL, below folder: URL) -> String? {
        guard url.isWithin(folder) else { return nil }
        return String(url.path.dropFirst(folder.path.count + 1))
    }
}
