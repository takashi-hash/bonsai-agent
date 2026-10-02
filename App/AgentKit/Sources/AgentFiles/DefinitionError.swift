/// Why a definition file cannot be used, in words for the person who wrote it.
public struct DefinitionError: Error, CustomStringConvertible {
    public let message: String

    init(_ message: String) {
        self.message = message
    }

    public var description: String { message }
}
