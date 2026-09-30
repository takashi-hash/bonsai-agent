import AgentFiles
import Testing

@testable import AgentUI

/// Typing "@" or "/" at the start of the input offers the agents, or the skills the parent can
/// read and the procedures.
struct SuggestionTests {
    func matching(_ input: String) -> [Suggestion] {
        Suggestion.matching(
            input, agents: [SampleDefinitions.agent("web"), SampleDefinitions.agent("files")],
            skills: [
                SampleDefinitions.skill("weather"), SampleDefinitions.skill("notes"), SampleDefinitions.skill("drafts", readableByParent: false),
            ],
            procedures: [SampleDefinitions.procedure("monthly-report")])
    }

    @Test func typingAnAtOrASlashOffersTheNamesThatMatch() {
        #expect(matching("@").map(\.text) == ["@web", "@files"])
        #expect(matching("@w").map(\.text) == ["@web"])
        #expect(matching("/").map(\.text) == ["/weather", "/notes", "/monthly-report"])
        #expect(matching("/n").map(\.text) == ["/notes"])
        #expect(matching("/m").map(\.description) == ["報告書を作る"])
        #expect(matching("@web 天気").isEmpty)
        #expect(matching("天気").isEmpty)
    }
}
