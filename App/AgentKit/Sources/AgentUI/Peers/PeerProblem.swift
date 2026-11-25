import PeerLink

/// What went wrong with another Mac, in the words the person reads: the one place with words for
/// every PeerLinkError (whose own description is technical). The cases the person can act on have
/// their own; the rest of PeerLink's are `link`, and anything else keeps its own text.
enum PeerProblem: Error, Equatable, Sendable {
    /// No Mac with its window open answered: the other Mac's 「この Mac を見つけてもらう」 is not on.
    case windowClosed
    /// One of the two people said the codes differ (or gave up), or the codes could not agree.
    case codesDiffered
    /// The 3 minutes of this Mac's window ran out.
    case timeRanOut
    case localNetworkDenied
    /// What was typed is not "IP アドレス:ポート".
    case badAddress
    /// Any other failure of the link.
    case link(PeerLinkError)
    /// A failure outside the link (the list of paired Macs cannot be read, a file cannot be removed).
    case other(String)

    init(_ error: any Error) {
        switch error {
        case let problem as PeerProblem: self = problem
        case PeerLinkError.refusedByPeer: self = .windowClosed
        case PeerLinkError.pairingAborted, PeerLinkError.confirmationFailed, PeerLinkError.commitmentMismatch:
            self = .codesDiffered
        case PeerLinkError.pairingClosed: self = .timeRanOut
        case PeerLinkError.localNetworkDenied: self = .localNetworkDenied
        case let error as PeerLinkError: self = .link(error)
        default: self = .other("\(error)")
        }
    }

    var text: String {
        switch self {
        case .windowClosed: "受付中の Mac が見つかりません。相手の Mac で［この Mac を見つけてもらう］を押してから、もう一度試してください。"
        case .codesDiffered: "コードが一致しなかったか、相手がやめたため、ペアリングしませんでした。"
        case .timeRanOut: "時間切れです（受付は 3 分まで）。もう一度始めてください。"
        case .localNetworkDenied:
            "ローカルネットワークの使用が許可されていません。システム設定の［プライバシーとセキュリティ］＞［ローカルネットワーク］で Bonsai Agent をオンにしてください。"
        case .badAddress: "「IP アドレス:ポート」の形で入れてください（例: 192.168.1.5:52341）。"
        case .link(let error): Self.words(for: error)
        case .other(let text): text
        }
    }

    /// The link's failures in the person's words; those with a case of their own read as that case.
    private static func words(for error: PeerLinkError) -> String {
        switch error {
        case .refusedByPeer: PeerProblem.windowClosed.text
        case .pairingAborted, .confirmationFailed, .commitmentMismatch: PeerProblem.codesDiffered.text
        case .pairingClosed: PeerProblem.timeRanOut.text
        case .localNetworkDenied: PeerProblem.localNetworkDenied.text
        case .identityUnavailable(let reason): "この Mac の鍵を用意できません（\(reason)）"
        case .notPaired: "ペアリングしていない Mac です"
        case .keyChanged(let peer): "「\(peer.name)」の鍵が前と違います。本人か確かめてから、もう一度ペアリングしてください"
        case .ownDevice: "この Mac 自身です"
        case .unexpectedPeer: "別の Mac につながりました"
        case .handshakeTimedOut: "相手の Mac が時間内に応答しませんでした"
        case .connectionFailed(let reason): "つながりません（\(reason)）"
        case .closed: "接続が切れました"
        case .unsupportedVersion(let version): "相手のアプリの版（\(version)）とやり取りできません。両方のアプリを新しくしてください"
        case .messageTooLarge(let bytes): "相手のメッセージが大きすぎます（\(bytes) バイト）"
        case .malformedMessage(let reason): "相手のメッセージが読めません（\(reason)）"
        case .unexpectedSequence(let expected, let received): "メッセージの順番が違います（\(expected) 番のはずが \(received) 番）"
        case .unknownSession: "知らない依頼についてのメッセージです"
        case .sessionInUse: "同じ依頼の中で 2 つ目の依頼が来ました"
        case .tooManyFiles(let count): "ファイルが多すぎます（\(count) 個）"
        case .quotaExceeded: "受け取るファイルが、1 つの依頼で受け取れる量を超えています"
        case .notEnoughSpace: "ディスクの空きが足りないため、ファイルを受け取れません"
        case .sizeMismatch(let name): "「\(name)」の大きさが知らされたものと違います"
        case .hashMismatch(let name): "「\(name)」の中身が知らされたものと違います（途中で壊れたか、書き換えられました）"
        case .unsafeFolder(let path): "受け取ったファイルの置き場所がフォルダではありません: \(path)"
        case .cannotWrite(let reason): "受け取ったファイルを書けません（\(reason)）"
        }
    }
}
