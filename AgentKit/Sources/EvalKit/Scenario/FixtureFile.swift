import DocumentFixtures

/// One file of a fixture: its path (as in Fixture) and its text, written in `format`; or, with
/// `copy`, a file kept next to the scenarios (a path from the scenarios' parent folder, such as
/// "fixtures/glossary_server.py") whose contents are used as the text, for what is too long to
/// write inside a scenario. "{definitions}" in the text stands for the scenario's definitions
/// folder (a server's command line names a script there).
public struct FixtureFile: Codable, Sendable {
    public var path: String
    public var text: String?
    public var copy: String?
    /// Defaults to text. Other formats test the readers (docx, rtf, pdf, png).
    public var format: DocumentFixtures.Format?

    public init(path: String, text: String?, copy: String? = nil, format: DocumentFixtures.Format?) {
        self.path = path
        self.text = text
        self.copy = copy
        self.format = format
    }
}
