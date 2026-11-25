import PeerLink

/// A file that comes back with a scripted Mac's reply (MacReply): its name and its text.
public struct ReplyFile: Codable, Sendable, SchemaKeyed {
    public var name: String
    public var text: String

    enum CodingKeys: String, CodingKey, CaseIterable {
        case name, text
    }

    /// Why the name is not one the app keeps as it is (NameCleaner), or nil: the scripted Mac saves
    /// the file under the name written here, so it must be the name the app would save it under.
    var conflict: String? {
        let kept = NameCleaner.fileName(name)
        return kept == name ? nil : "返事のファイル名「\(name)」は、アプリが受け取ると「\(kept)」になります"
    }
}
