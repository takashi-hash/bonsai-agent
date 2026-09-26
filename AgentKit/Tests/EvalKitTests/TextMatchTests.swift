import Testing

@testable import EvalKit

struct TextMatchTests {
    @Test func ignoresWhitespaceAndCase() {
        #expect(TextMatch.contains("参加者は 3 名", "3名"))
        #expect(TextMatch.contains("ORCHID-42", "orchid-42"))
        #expect(!TextMatch.contains("3名", "4名"))
    }

    @Test func excerptsAreOneShortLine() {
        let excerpt = TextMatch.excerpt(String(repeating: "あ\n", count: 200))
        #expect(!excerpt.contains("\n"))
        #expect(excerpt.count == 121)
    }
}
