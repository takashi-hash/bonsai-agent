/// A paired Mac a scenario declares (top-level `macs`), for the agent to ask with ask_agent: its
/// name, as it gave it when pairing (the menu names it by the app's MacHandle), and how it answers:
/// each request gets the first reply that fits the text the Mac received (MacReply.when; ScriptedMacs
/// answers), and a request no reply fits fails ("相手の Mac で失敗しました").
public struct ScriptedMac: Codable, Sendable, SchemaKeyed {
    public var name: String
    public var replies: [MacReply]

    enum CodingKeys: String, CodingKey, CaseIterable {
        case name, replies
    }

    static let nested: [CodingKeys: ScenarioSchema] = [.replies: .array(MacReply.schema)]
}
