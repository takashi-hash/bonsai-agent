import Testing

@testable import AgentCore

/// The app's notes go in front of the person's text, each on a line of its own; without notes the
/// text goes as it is.
struct MessageNotesTests {
    @Test func eachNoteIsALineInFrontOfTheText() {
        #expect(MessageNotes.message("ありがとう", after: ["［依頼しました］", "［結果: 火曜\n2 行目］"]) == "［依頼しました］\n［結果: 火曜\n2 行目］\nありがとう")
        #expect(MessageNotes.message("ありがとう", after: []) == "ありがとう")
    }
}
