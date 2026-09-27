/// What every kind of definition can do: say its kind and name, and write itself as its file
/// (the text `init(reading:file:)` reads back), so the ライブラリ window's forms check and write a
/// definition the same way for every kind.
public protocol DefinitionFile: Sendable {
    static var kind: DefinitionKind { get }
    var name: String { get }
    var fileText: String { get }
}
