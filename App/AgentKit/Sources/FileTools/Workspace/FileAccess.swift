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
/// And after untrusted text came into the same answer (a web page), changing an existing file is
/// asked about: the text may have told the model to do it (see TurnRecord).
/// In peer mode (the conversation holds the other Mac's text, or its reply came into this answer:
/// ToolCallContext.peerMode) the reach is the working folders only
/// and every change is asked about, except adding and rewriting files in the conversation's own
/// folder (AccessRules).
public actor FileAccess {
    let home: URL
    let folders: any WorkingFolders
    let approver: any Approver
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
        let rules = AccessRules.now
        guard let scope = Self.innermost(containing: url, in: rules.reachesHome ? workingFolders + [home] : workingFolders) else {
            throw rules.outside(names.shown(url))
        }
        try checkNoLinks(from: scope, to: url, names: names)
    }

    /// Throws unless `url` may leave this Mac with a request to another Mac (the files its task
    /// names): inside a working folder, through no symbolic link, in any mode. Only what the working
    /// folders hold leaves this Mac, even when the rest of the home folder can be read.
    func checkSendable(_ url: URL) async throws {
        let workingFolders = await workingFolders()
        let names = pathNames(workingFolders)
        guard let folder = Self.innermost(containing: url, in: workingFolders) else {
            throw FileToolError.outsideWorkingFolders(names.shown(url))
        }
        try checkNoLinks(from: folder, to: url, names: names)
    }

    /// Throws unless `url` may be changed; outside the working folders, asks the person first.
    /// - action: what the tool is about to do, shown to the person (for example "ファイルを作る").
    /// - kind: what the change does to the thing at `url`, which decides whether it is asked about
    ///   after untrusted text (AccessRules).
    public func checkChangeable(_ url: URL, action: String, kind: ChangeKind) async throws {
        try await checkChangeable(url, action: action, kind: kind, under: .now)
    }

    /// Throws unless `source` may be moved to `destination`. A move is one change, so it gets one
    /// card after untrusted text, about what moves; the destination only has to be in reach.
    func checkMovable(_ source: URL, to destination: URL) async throws {
        let rules = AccessRules.now
        try await checkChangeable(source, action: "移動する", kind: .removes, under: rules)
        _ = try await checkInReach(destination, action: "移動する", under: rules)
    }

    private func checkChangeable(_ url: URL, action: String, kind: ChangeKind, under rules: AccessRules) async throws {
        let shown = try await checkInReach(url, action: action, under: rules)
        if rules.asksAbout(kind, at: url) {
            try await askAfterUntrustedText(url, shown: shown, action: action)
        }
    }

    /// Throws unless `url` is in reach for a change; outside the working folders, asks the person
    /// first whether the folder may become one. Returns how the model sees `url`.
    private func checkInReach(_ url: URL, action: String, under rules: AccessRules) async throws -> String {
        let workingFolders = await workingFolders()
        let names = pathNames(workingFolders)
        if url.path == home.path || workingFolders.contains(where: { $0.isWithin(url) }) {
            throw FileToolError.cannotChangeWorkingFolder(names.shown(url))
        }
        if let folder = Self.innermost(containing: url, in: workingFolders) {
            try checkNoLinks(from: folder, to: url, names: names)
        } else {
            guard rules.reachesHome, url.isWithin(home) else { throw rules.outside(names.shown(url)) }
            try checkNoLinks(from: home, to: url, names: names)
            let folder = url.nearestExistingFolder
            guard folder.path != home.path else { throw FileToolError.homeFolderTop(names.shown(url)) }
            try await askToAdd(folder, shown: names.fromHome(folder), for: "\(action): \(names.shown(url))")
        }
        return names.shown(url)
    }

    private func pathNames(_ workingFolders: [URL]) -> PathNames {
        PathNames(home: home, main: workingFolders.first ?? home)
    }

    private func askToAdd(_ folder: URL, shown: String, for reason: String) async throws {
        guard !refused.contains(folder.path) else { throw FileToolError.folderNotAllowed(shown) }
        let request = ApprovalRequest(action: "作業フォルダに追加", target: shown, detail: reason, reversibility: .irreversible)
        guard await approver.requestApproval(request) else {
            refused.insert(folder.path)
            ToolCallContext.turn?.noteRefusal()
            throw FileToolError.folderNotAllowed(shown)
        }
        await folders.add(folder)
    }

    /// Asked only after untrusted text came into this answer (in peer mode, always); the card names
    /// where it came from (ToolCallContext.untrustedSource), and a refusal holds for the rest of the answer.
    private func askAfterUntrustedText(_ url: URL, shown: String, action: String) async throws {
        guard let source = ToolCallContext.untrustedSource else { return }
        let request = ApprovalRequest(action: action, target: shown, reason: Self.reason(after: source), reversibility: .reversible)
        guard await approver.requestApprovalOnce(request, key: "refused-change:\(url.path)") else {
            throw FileToolError.changeRefused(shown, after: source)
        }
    }

    /// Why the change card appears, its title: a change after what.
    private static func reason(after source: UntrustedSource) -> String {
        switch source {
        case .webPage: "ウェブページを読んだ後の変更"
        case .otherMac: "ほかの Mac から来た文の後の変更"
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
