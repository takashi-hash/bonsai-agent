/// What is selected in the ライブラリ window's list.
enum LibraryItem: Hashable {
    case agent(String)
    case skill(String)
    case procedure(String)
    case tool(String)
    case server(String)
}
