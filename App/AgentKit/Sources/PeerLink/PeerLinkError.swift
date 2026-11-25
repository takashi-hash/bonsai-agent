import Foundation

/// Why pairing, a connection, a message or a received file failed. The text is for the person (the
/// pairing screen, the request's card); none of it goes to the model.
public enum PeerLinkError: Error, Equatable, Sendable, CustomStringConvertible {
    /// The keychain, the certificate or the TLS identity could not be made or read.
    case identityUnavailable(String)

    // Who is on the other side
    /// The other side's key is not one this Mac paired with.
    case notPaired
    /// A device this Mac paired with came back with a different key (reinstalled, or someone
    /// pretending to be it). It must be paired again.
    case keyChanged(PairedPeer)
    /// The other side is this Mac itself (or a copy of its identity).
    case ownDevice
    /// The address answered with a different Mac from the one asked for.
    case unexpectedPeer
    /// The other Mac turned this one away in the handshake: it does not have this Mac paired (any
    /// more), or its pairing window is closed.
    case refusedByPeer

    // Pairing
    /// Pairing is not accepted now: the window is closed, its time is up or its attempts are used.
    case pairingClosed
    /// What the other Mac revealed is not what it committed to first.
    case commitmentMismatch
    /// The other Mac's confirmation does not match this side's transcript.
    case confirmationFailed
    /// The other side ended the pairing (its person saw a different code, or gave up).
    case pairingAborted

    // The connection and its messages
    /// macOS does not let the app use the local network (System Settings > Privacy & Security >
    /// Local Network).
    case localNetworkDenied
    case handshakeTimedOut
    case connectionFailed(String)
    /// The other side closed the connection in the middle of an exchange.
    case closed
    case unsupportedVersion(Int)
    case messageTooLarge(Int)
    case malformedMessage(String)
    /// A message's sequence number is not the next one (repeated or old).
    case unexpectedSequence(expected: UInt64, received: UInt64)
    /// A message names a session this Mac has not opened with that Mac.
    case unknownSession
    /// A second request in a session that already has one.
    case sessionInUse

    // Received files
    case tooManyFiles(Int)
    /// The files would take the session past its quota.
    case quotaExceeded
    /// The disk would have too little space left after the files.
    case notEnoughSpace
    /// A file came with a different size from the one declared.
    case sizeMismatch(String)
    /// A file's content does not match its declared SHA-256.
    case hashMismatch(String)
    /// The folder for received files is a symbolic link or not a folder.
    case unsafeFolder(String)
    case cannotWrite(String)

    public var description: String {
        switch self {
        case .identityUnavailable(let reason): "この Mac の鍵を用意できません（\(reason)）"
        case .notPaired: "ペアリングしていない Mac です"
        case .keyChanged(let peer): "「\(peer.name)」の鍵が前と違います。本人か確かめてから、もう一度ペアリングしてください"
        case .ownDevice: "この Mac 自身です"
        case .unexpectedPeer: "別の Mac につながりました"
        case .refusedByPeer: "相手の Mac が受け付けませんでした（ペアリングが解除されたか、ペアリングの受付が終わっています）"
        case .pairingClosed: "ペアリングの受付は終わっています。もう一度受付を始めてください"
        case .commitmentMismatch: "相手の鍵が最初に約束したものと違うため、ペアリングを中止しました"
        case .confirmationFailed: "相手の確認が合わないため、ペアリングを中止しました"
        case .pairingAborted: "相手がペアリングを中止しました"
        case .localNetworkDenied:
            "ローカルネットワークの使用が許可されていません。システム設定の［プライバシーとセキュリティ］＞［ローカルネットワーク］で Bonsai Agent をオンにしてください"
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
