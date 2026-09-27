import AgentFiles

/// What is selected in the ライブラリ window's list: a definition, by its kind and name.
struct LibraryItem: Hashable {
    let kind: DefinitionKind
    let name: String
}
