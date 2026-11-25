/// A paired Mac a scenario declares (top-level `macs`), for the agent to ask with ask_agent: its
/// name, as it gave it when pairing (the menu names it "mac:" and the name with its spaces as "-",
/// as the app does), and how it answers. It answers each request with the first reply that fits the
/// task (MacReply.when); a request no reply fits fails ("相手の Mac で失敗しました").
public struct ScriptedMac: Codable, Sendable, SchemaKeyed {
    public var name: String
    public var replies: [MacReply]

    enum CodingKeys: String, CodingKey, CaseIterable {
        case name, replies
    }

    static let nested: [CodingKeys: ScenarioSchema] = [.replies: .array(MacReply.schema)]

    /// How ask_agent's menu names it (PeerHandle in the app).
    var handle: String {
        "mac:" + name.split(whereSeparator: \.isWhitespace).joined(separator: "-")
    }

    /// The reply to `task`, as the agent wrote it: the first whose `when` it contains (spaces and
    /// case ignored), or that has none.
    func reply(to task: String) -> MacReply? {
        replies.first { reply in reply.when.map { TextMatch.contains(task, $0) } ?? true }
    }
}
