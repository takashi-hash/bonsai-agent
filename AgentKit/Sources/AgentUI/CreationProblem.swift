/// Why a definition made in the ライブラリ window was not written: what to fix, in words for the
/// person (from the file's own check, or a name already taken).
struct CreationProblem: Error, CustomStringConvertible {
    let description: String

    init(_ description: String) {
        self.description = description
    }
}
