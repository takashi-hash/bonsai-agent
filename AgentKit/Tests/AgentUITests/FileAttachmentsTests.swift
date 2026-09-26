import Foundation
import Testing

@testable import AgentUI

/// Paths follow the text separated by spaces, one with a space in it in quotes, and a space after
/// them so the message can go on.
@MainActor
struct FileAttachmentsTests {
    @Test func pathsFollowTheTextSeparatedBySpaces() {
        let attachments = FileAttachments { $0.lastPathComponent }
        let plan = URL(fileURLWithPath: "/Users/a/Desktop/plan.txt")
        let minutes = URL(fileURLWithPath: "/Users/a/Desktop/会議 資料.txt")

        #expect(attachments.text(adding: [plan], to: "") == "plan.txt ")
        #expect(attachments.text(adding: [plan, minutes], to: "この2つを比べて") == "この2つを比べて plan.txt \"会議 資料.txt\" ")
    }
}
