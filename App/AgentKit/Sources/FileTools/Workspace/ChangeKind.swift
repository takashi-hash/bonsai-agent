/// What a change does to the thing at its path, which decides when the person is asked about it
/// (AccessRules).
public enum ChangeKind: Sendable {
    /// Makes something new: a file or a folder.
    case adds
    /// Changes a file's content where it is.
    case rewrites
    /// Takes it away from where it is: to the Trash, or moved elsewhere.
    case removes
}
