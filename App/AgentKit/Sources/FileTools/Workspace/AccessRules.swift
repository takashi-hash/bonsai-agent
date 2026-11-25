import Foundation
import ToolKit

/// Where FileAccess reaches and which changes it asks about once untrusted text came into the
/// answer, as one table. Peer mode (`ToolCallContext.peerMode`: the conversation holds the other
/// Mac's text, so that text is there from the answer's start, or a reply from it came into the
/// answer, from then on) and the conversation's own folder
/// (`ConversationScope.ownFolder`) change it:
///                   reach (look and change)                     adds    rewrites   removes
///   normal          the home folder and the working folders     -       asked      asked
///   peer            the working folders only                    asked   asked      asked
///   own folder      as the mode's, never wider                  -       -          asked
/// In its own folder (a request's `received/<short id>/`) adding and rewriting files is the
/// conversation's own business; taking something away (to the Trash, or moved) is asked about as
/// anywhere. In peer mode no working folder is added either: one would stay a working folder after
/// this conversation, so the other Mac's text could widen what every later conversation may change.
struct AccessRules {
    /// Whether the tools reach the rest of the home folder: look anywhere in it, and ask to add a
    /// folder there before changing something in it.
    let reachesHome: Bool
    /// Whether adding something new is asked about too, not only changing what exists.
    let asksAboutNewThings: Bool
    /// Where adding and rewriting are not asked about.
    let ownFolder: URL?

    /// The rules for the work running now.
    static var now: AccessRules {
        let peerMode = ToolCallContext.peerMode
        return AccessRules(reachesHome: !peerMode, asksAboutNewThings: peerMode, ownFolder: ToolCallContext.conversation?.ownFolder)
    }

    /// Whether a change of `kind` to `url` is asked about after untrusted text.
    func asksAbout(_ kind: ChangeKind, at url: URL) -> Bool {
        let inOwnFolder = ownFolder.map(url.isWithin) ?? false
        switch kind {
        case .adds: return asksAboutNewThings && !inOwnFolder
        case .rewrites: return !inOwnFolder
        case .removes: return true
        }
    }

    /// The refusal for a path beyond the reach (in normal mode, outside the home folder).
    func outside(_ shown: String) -> FileToolError {
        reachesHome ? .outsideReach(shown) : .outsideWorkingFolders(shown)
    }
}
