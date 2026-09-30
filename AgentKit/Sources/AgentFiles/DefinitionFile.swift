import Foundation

/// What every kind of definition can do: say its kind, its name, its one line and its file, read
/// itself from a file's text and write itself as that text. So the folders are read, the forms'
/// definitions checked, their files written and the lists drawn the same way for every kind,
/// without a list of the kinds.
public protocol DefinitionFile: Sendable {
    static var kind: DefinitionKind { get }
    var name: String { get }
    /// One line saying when it is used or what it does: what a list of definitions shows.
    var description: String { get }
    /// The file it was read from (or will be written to).
    var file: URL { get }
    /// The definition as its file is written: the text `init(reading:file:)` reads back.
    var fileText: String { get }

    /// Reads a file's text; throws a `DefinitionError` saying what to fix.
    init(reading text: String, file: URL) throws
}
