import AgentFiles

/// What is selected in the ライブラリ window's list: a definition, by its kind and name.
struct LibraryItem: Hashable {
    let kind: DefinitionKind
    let name: String
}

extension LibraryItem {
    /// The item of this definition.
    init(_ definition: some DefinitionFile) {
        self.init(kind: type(of: definition).kind, name: definition.name)
    }
}
