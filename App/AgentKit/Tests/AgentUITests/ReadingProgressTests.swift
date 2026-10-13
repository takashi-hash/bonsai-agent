import Testing

@testable import AgentUI

/// Which reads show how far they have come.
struct ReadingProgressTests {
    @Test func aReadIsShownUntilItIsDone() {
        #expect(ReadingProgress.after(done: 1_024, of: 4_096) == ReadingProgress(fraction: 0.25))
        #expect(ReadingProgress.after(done: 1_024, of: 4_096)?.label == "読んでいます 25%")
        #expect(ReadingProgress.after(done: 4_096, of: 4_096) == nil)
    }
}
