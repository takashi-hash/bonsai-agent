/// A fixed procedure a turn starts instead of sending a message, as the person does with "/name":
/// its name, and values for its inputs (a missing one takes the definition's default).
public struct ProcedureCall: Codable, Sendable, SchemaKeyed {
    public var name: String
    public var inputs: [String: String]?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case name, inputs
    }
}
