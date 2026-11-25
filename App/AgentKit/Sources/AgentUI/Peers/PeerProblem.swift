import PeerLink

/// What went wrong with another Mac, in the words the settings show. The cases the person can act on
/// have their own; the rest keep PeerLink's own text.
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
    case other(String)

    init(_ error: any Error) {
        switch error {
        case let problem as PeerProblem: self = problem
        case PeerLinkError.refusedByPeer: self = .windowClosed
        case PeerLinkError.pairingAborted, PeerLinkError.confirmationFailed, PeerLinkError.commitmentMismatch:
            self = .codesDiffered
        case PeerLinkError.pairingClosed: self = .timeRanOut
        case PeerLinkError.localNetworkDenied: self = .localNetworkDenied
        default: self = .other("\(error)")
        }
    }

    var text: String {
        switch self {
        case .windowClosed: "受付中の Mac が見つかりません。相手の Mac で［この Mac を見つけてもらう］を押してから、もう一度試してください。"
        case .codesDiffered: "コードが一致しなかったか、相手がやめたため、ペアリングしませんでした。"
        case .timeRanOut: "時間切れです（受付は 3 分まで）。もう一度始めてください。"
        case .localNetworkDenied: "\(PeerLinkError.localNetworkDenied)。"
        case .badAddress: "「IP アドレス:ポート」の形で入れてください（例: 192.168.1.5:52341）。"
        case .other(let text): text
        }
    }
}
