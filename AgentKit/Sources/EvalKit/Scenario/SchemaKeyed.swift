/// A type read from a scenario file whose keys are checked (ScenarioSchema): the keys it may have
/// are its CodingKeys, written once in the type, and `nested` says which of them hold another
/// checked type. A key the type does not decode is then refused instead of ignored.
protocol SchemaKeyed {
    associatedtype CodingKeys: CodingKey & CaseIterable & Hashable
    /// The keys whose values are checked in turn; the others hold plain values.
    static var nested: [CodingKeys: ScenarioSchema] { get }
}

extension SchemaKeyed {
    static var nested: [CodingKeys: ScenarioSchema] { [:] }

    static var schema: ScenarioSchema {
        .object(Dictionary(uniqueKeysWithValues: CodingKeys.allCases.map { ($0.stringValue, nested[$0] ?? .value) }))
    }
}
