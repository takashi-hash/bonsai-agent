/// The keys a scenario file may use. JSON decoding ignores unknown keys, so a misspelled key would
/// silently switch its check off; this schema turns that into an error instead. It is made from
/// the types the file is decoded into (SchemaKeyed), so a key is written in one place only.
indirect enum ScenarioSchema: Sendable {
    case object([String: ScenarioSchema])
    case array(ScenarioSchema)
    case value

    /// A description of the first key the scenario schema does not know, or nil.
    static func unknownKey(in json: Any) -> String? {
        Scenario.schema.unknownKey(in: json, at: "")
    }

    func unknownKey(in json: Any, at path: String) -> String? {
        switch self {
        case .value:
            return nil
        case .array(let element):
            guard let items = json as? [Any] else { return nil }
            for (index, item) in items.enumerated() {
                if let problem = element.unknownKey(in: item, at: "\(path)[\(index)]") { return problem }
            }
            return nil
        case .object(let keys):
            guard let object = json as? [String: Any] else { return nil }
            for (key, value) in object.sorted(by: { $0.key < $1.key }) {
                let childPath = path.isEmpty ? key : path + "." + key
                guard let child = keys[key] else {
                    return "知らないキー \(childPath)（書き間違いの可能性）"
                }
                if let problem = child.unknownKey(in: value, at: childPath) { return problem }
            }
            return nil
        }
    }
}
