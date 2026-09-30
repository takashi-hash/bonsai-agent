/// The files and folders a scenario starts with. Paths are relative to the working folder;
/// ~/… is in the home folder (outside the working folder), {site}/… a web page served while the
/// case runs, {definitions}/… a definition file of the scenario's own (Agents/<name>.md,
/// Skills/<name>/SKILL.md, Procedures/<name>.md, Tools/<name>.md, MCP/<name>.md), read with the
/// app's own ones.
public struct Fixture: Codable, Sendable, SchemaKeyed {
    public var files: [FixtureFile]?
    public var folders: [String]?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case files, folders
    }

    static let nested: [CodingKeys: ScenarioSchema] = [.files: .array(FixtureFile.schema)]
}
