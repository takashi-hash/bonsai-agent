import Foundation
import ToolKit

/// Where the file tools may look and where they may change things:
///   look (list, read)  anywhere in the home folder and in the working folders, without asking
///   change             inside the working folders, without asking. Elsewhere in the home folder the
///                      person is asked once whether the folder may become a working folder; a folder
///                      they refused is not asked about again in this conversation. Never the home
///                      folder itself: one yes would allow changing everything in it, so what sits
///                      directly in it is left alone
///   neither            outside the home folder (unless it is a working folder), and through any
///                      symbolic link: a link can lead anywhere, even to a file that does not exist yet
/// And after a web page came into the same answer, changing an existing file is asked about: the
/// page may have told the model to do it (see TurnRecord).
public actor FileAccess {
    /// The home folder, the working folders and the cards, shared with tools that are not file
    /// tools (a command from a definition file runs in the first folder, reads "~/" as this home
    /// and asks through the same cards).
    nonisolated public let home: URL
    nonisolated public let folders: any WorkingFolders
    nonisolated public let approver: any Approver
    private var refused: Set<String> = []

    public init(home: URL, folders: any WorkingFolders, approver: any Approver) {
        self.home = home.standardizedFileURL.resolvingSymlinksInPath()
        self.folders = folders
        self.approver = approver
    }

    /// The working folders now, spelled like the URLs from `PathNames` so paths can be compared.
    public func workingFolders() async -> [URL] {
        await folders.current().map { $0.standardizedFileURL.resolvingSymlinksInPath() }
    }

    /// How paths are named now: relative paths start in the first working folder, which the person
    /// can change at any time (the home folder when there is no working folder).
    public func names() async -> PathNames {
        pathNames(await workingFolders())
    }

    /// Throws unless `url` may be looked at.
    public func checkReadable(_ url: URL) async throws {
        let workingFolders = await workingFolders()
        let names = pathNames(workingFolders)
        guard let scope = Self.innermost(containing: url, in: workingFolders + [home]) else {
            throw FileToolError.outsideReach(names.shown(url))
        }
        try checkNoLinks(from: scope, to: url, names: names)
    }

    /// Throws unless `url` may be changed; outside the working folders, asks the person first.
    /// - action: what the tool is about to do, shown to the person (for example "ファイルを作る").
    /// - changesExisting: whether the change alters something that exists (edit, move, trash)
    ///   rather than adding something new.
    public func checkChangeable(_ url: URL, action: String, changesExisting: Bool) async throws {
        let workingFolders = await workingFolders()
        let names = pathNames(workingFolders)
        if url.path == home.path || workingFolders.contains(where: { $0.isWithin(url) }) {
            throw FileToolError.cannotChangeWorkingFolder(names.shown(url))
        }
        if let folder = Self.innermost(containing: url, in: workingFolders) {
            try checkNoLinks(from: folder, to: url, names: names)
        } else {
            guard url.isWithin(home) else { throw FileToolError.outsideReach(names.shown(url)) }
            try checkNoLinks(from: home, to: url, names: names)
            let folder = url.nearestExistingFolder
            guard folder.path != home.path else { throw FileToolError.homeFolderTop(names.shown(url)) }
            try await askToAdd(folder, shown: names.fromHome(folder), for: "\(action): \(names.shown(url))")
        }
        if changesExisting {
            try await askAfterUntrustedText(url, action: action, names: names)
        }
    }

    private func pathNames(_ workingFolders: [URL]) -> PathNames {
        PathNames(home: home, main: workingFolders.first ?? home)
    }

    private func askToAdd(_ folder: URL, shown: String, for reason: String) async throws {
        guard !refused.contains(folder.path) else { throw FileToolError.folderNotAllowed(shown) }
        let request = ApprovalRequest(action: "作業フォルダに追加", target: shown, detail: reason)
        guard await approver.requestApproval(request) else {
            refused.insert(folder.path)
            ToolCallContext.turn?.noteRefusal()
            throw FileToolError.folderNotAllowed(shown)
        }
        await folders.add(folder)
    }

    /// Asked only when a web page came into this answer; a refusal holds for the rest of the answer.
    private func askAfterUntrustedText(_ url: URL, action: String, names: PathNames) async throws {
        guard let turn = ToolCallContext.turn, turn.sawUntrustedText else { return }
        let shown = names.shown(url)
        let key = "refused-change:\(url.path)"
        guard !turn.remembers(key) else { throw FileToolError.changeAfterWebRefused(shown) }
        let request = ApprovalRequest(action: "ウェブページを読んだ後の変更", target: shown, detail: action)
        guard await approver.requestApproval(request) else {
            turn.remember(key)
            turn.noteRefusal()
            throw FileToolError.changeAfterWebRefused(shown)
        }
    }

    /// Every folder and file on the way from `scope` down to `url` must be a real one, not a link.
    private func checkNoLinks(from scope: URL, to url: URL, names: PathNames) throws {
        var current = scope
        for component in url.pathComponents.dropFirst(scope.pathComponents.count) {
            current.append(path: component)
            if current.isSymbolicLink { throw FileToolError.symbolicLink(names.shown(current)) }
        }
    }

    /// The deepest of `folders` that `url` is in (a working folder can be inside the home folder).
    static func innermost(containing url: URL, in folders: [URL]) -> URL? {
        folders.filter { url.isWithin($0) }.max { $0.path.count < $1.path.count }
    }
}
