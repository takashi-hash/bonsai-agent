import DocumentFixtures

/// One file of a fixture: its path (as in Fixture) and its text, written in `format`.
public struct FixtureFile: Codable, Sendable {
    public var path: String
    public var text: String
    /// Defaults to text. Other formats test the readers (docx, rtf, pdf, png).
    public var format: DocumentFixtures.Format?
}
