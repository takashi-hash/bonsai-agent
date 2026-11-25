import Testing

@testable import AgentUI

/// Typing "@" or "/" at the start of the input offers the agents and then the paired Macs, or the
/// skills the parent can read and the procedures.
struct SuggestionTests {
    func matching(_ input: String) throws -> [Suggestion] {
        Suggestion.matching(
            input, agents: [SampleDefinitions.agent("web"), SampleDefinitions.agent("files")],
            skills: [
                SampleDefinitions.skill("weather"), SampleDefinitions.skill("notes"), SampleDefinitions.skill("drafts", readableByParent: false),
            ],
            procedures: [SampleDefinitions.procedure("monthly-report")], macs: PeerHandle.handles(for: [try TestMac("Studio").asPeer]))
    }

    @Test func typingAnAtOrASlashOffersTheNamesThatMatch() throws {
        #expect(try matching("@").map(\.text) == ["@web", "@files", "@mac:Studio"])
        #expect(try matching("@m").map(\.description) == ["ほかの Mac（Studio）に頼む"])
        #expect(try matching("@w").map(\.text) == ["@web"])
        #expect(try matching("/").map(\.text) == ["/weather", "/notes", "/monthly-report"])
        #expect(try matching("/n").map(\.text) == ["/notes"])
        #expect(try matching("/m").map(\.description) == ["報告書を作る"])
        #expect(try matching("@web 天気").isEmpty)
        #expect(try matching("天気").isEmpty)
    }
}
