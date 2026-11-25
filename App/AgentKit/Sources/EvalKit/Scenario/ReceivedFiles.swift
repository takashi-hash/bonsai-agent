import Foundation
import PeerLink

/// The files another Mac sent, as a scenario names them (PeerRequest.files, PeerResult.files): each
/// `received/<8 hex digits>/<name>` from the main working folder, where the app saves the files of
/// one session (ReceivedFolder), under a name the app keeps (NameCleaner); all of them in one such
/// folder; and each put there by the fixture. A request's files' folder is its own folder, so a path
/// anywhere else would run a request as the app never runs one.
enum ReceivedFiles {
    /// Why `paths` are not the files of one session, or nil.
    /// - fixture: the paths of the fixture's files.
    static func problem(in paths: [String], fixture: Set<String>) -> String? {
        if let odd = paths.first(where: { !isReceived($0) }) {
            return "\(odd) は received/<16 進 8 文字>/<アプリが付ける名前> ではありません（アプリが受け取ったファイルを置く場所）"
        }
        if Set(paths.map { ($0 as NSString).deletingLastPathComponent }).count > 1 {
            return "受け取ったファイルが 2 つ以上のフォルダにあります（1 回の依頼や返事のファイルは 1 つの received/<短い id>/ に入ります）"
        }
        if let missing = paths.first(where: { !fixture.contains($0) }) {
            return "受け取ったファイル \(missing) が fixture にありません"
        }
        return nil
    }

    private static func isReceived(_ path: String) -> Bool {
        let parts = path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        return parts.count == 3 && parts[0] == "received"
            && parts[1].count == 8 && parts[1].allSatisfy { $0.isHexDigit && !$0.isUppercase }
            && !parts[2].isEmpty && NameCleaner.fileName(parts[2]) == parts[2]
    }
}
