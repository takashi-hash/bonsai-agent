import Foundation

/// Where one pairing is, as the settings show it (PairingFlow moves it along).
enum PairingState: Equatable, Sendable {
    /// What this Mac is waiting for before there is a code.
    enum Waiting: Equatable, Sendable {
        /// Its window is open until `closesAt`, for another Mac to find it; `addresses` are for
        /// typing on that Mac when Bonjour cannot reach this one.
        case toBeFound(closesAt: Date, addresses: [String])
        /// It tries the Macs nearby, one after another, for one whose window is open.
        case searching
        /// A pairing is under way: with the Mac that found this one, or at the address the person typed.
        case connecting
    }

    case idle
    case waiting(Waiting)
    /// Both screens show `code`; the person compares it. `replacing` names an earlier pairing with
    /// the same Mac under another key (its key changed).
    case codeShown(code: String, peerName: String, replacing: String?)
    /// The person said the codes match; the other Mac's person has yet to.
    case confirming(code: String, peerName: String)
    case confirmed(peerName: String)
    /// The person said the codes differ: nothing was saved.
    case rejected
    case failed(PeerProblem)
}
