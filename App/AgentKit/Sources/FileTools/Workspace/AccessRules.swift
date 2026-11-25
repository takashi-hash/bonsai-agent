import ToolKit

/// What peer mode (`ToolCallContext.peerMode`: the conversation holds the other Mac's text) changes
/// in FileAccess, as one table:
///             reach (look and change)                     asked about after untrusted text
///   normal    the home folder and the working folders     changes to what exists
///   peer      the working folders only                    every change, adding something new too
/// In peer mode no working folder is added either: one would stay a working folder after this
/// conversation, so the other Mac's text could widen what every later conversation may change.
struct AccessRules {
    /// Whether the tools reach the rest of the home folder: look anywhere in it, and ask to add a
    /// folder there before changing something in it.
    let reachesHome: Bool
    /// Whether adding something new is asked about too, not only changing what exists.
    let asksAboutNewThings: Bool

    static let normal = AccessRules(reachesHome: true, asksAboutNewThings: false)
    static let peer = AccessRules(reachesHome: false, asksAboutNewThings: true)

    /// The rules for the work running now.
    static var now: AccessRules {
        ToolCallContext.peerMode ? .peer : .normal
    }

    /// The refusal for a path beyond the reach (in normal mode, outside the home folder).
    func outside(_ shown: String) -> FileToolError {
        reachesHome ? .outsideReach(shown) : .outsideWorkingFolders(shown)
    }
}
