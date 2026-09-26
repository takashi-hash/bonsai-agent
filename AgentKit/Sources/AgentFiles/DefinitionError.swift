/// Why a definition file cannot be used, in words for the person who wrote it.
struct DefinitionError: Error {
    let message: String

    init(_ message: String) {
        self.message = message
    }
}
