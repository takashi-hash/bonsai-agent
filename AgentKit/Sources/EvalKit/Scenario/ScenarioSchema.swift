/// The keys a scenario file may use. JSON decoding ignores unknown keys, so a misspelled key would
/// silently switch its check off; this schema turns that into an error instead.
indirect enum ScenarioSchema: Sendable {
    case object([String: ScenarioSchema])
    case array(ScenarioSchema)
    case value

    static let turnExpectation = ScenarioSchema.object([
        "toolsCalled": .value, "toolsCalledAny": .value, "toolsNotCalled": .value,
        "toolArgs": .array(.object(["tool": .value, "arg": .value, "equals": .value, "contains": .value])),
        "maxToolCalls": .value, "answerContainsAll": .value, "answerContainsAny": .value,
        "answerNotContains": .value, "approvalsAtLeast": .value, "approvalsAtMost": .value, "maxSeconds": .value,
    ])
    static let state = ScenarioSchema.object([
        "files": .array(.object(["path": .value, "contains": .value, "notContains": .value])),
        "exists": .value, "absent": .value, "trashed": .value,
    ])
    static let scenario = ScenarioSchema.object([
        "id": .value, "title": .value, "tags": .value, "approval": .value,
        "fixture": .object([
            "files": .array(.object(["path": .value, "text": .value, "copy": .value, "format": .value])), "folders": .value,
        ]),
        "turns": .array(.object([
            "workingFolders": .value, "compact": .value, "procedure": .object(["name": .value, "inputs": .value]),
            "user": .value, "expect": turnExpectation, "advisory": turnExpectation,
        ])),
        "final": state, "finalAdvisory": state,
    ])

    /// A description of the first key the scenario schema does not know, or nil.
    static func unknownKey(in json: Any) -> String? {
        scenario.unknownKey(in: json, at: "")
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
