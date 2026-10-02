import Testing

@testable import AgentUI

/// How the library list arranges a kind the parent's list shows some of: the listed ones first
/// and the others folded, the 常時 mark only while some are not listed, and a filter's matches in
/// one list.
struct FoldedRowsTests {
    struct Name: Identifiable, Equatable {
        let id: String
    }

    func names(_ ids: String...) -> [Name] {
        ids.map(Name.init)
    }

    @Test func theListedComeFirstWithTheMarkAndTheOthersFold() {
        let rows = FoldedRows(listed: names("web", "files"), others: names("terms"), matches: nil)

        #expect(rows.shown.map(\.entry) == names("web", "files"))
        #expect(rows.shown.map(\.isTagged) == [true, true])
        #expect(rows.folded == names("terms"))
    }

    @Test func nothingIsMarkedWhileAllAreListed() {
        let rows = FoldedRows(listed: names("web", "files"), others: [], matches: nil)

        #expect(rows.shown.map(\.isTagged) == [false, false])
        #expect(rows.folded.isEmpty)
    }

    @Test func aFilterShowsEveryMatchInOneListAndMarksTheListedOnes() {
        let rows = FoldedRows(listed: names("web"), others: names("terms", "files"), matches: names("terms", "web"))

        #expect(rows.shown.map(\.entry) == names("terms", "web"))
        #expect(rows.shown.map(\.isTagged) == [false, true])
        #expect(rows.folded.isEmpty)
    }
}
