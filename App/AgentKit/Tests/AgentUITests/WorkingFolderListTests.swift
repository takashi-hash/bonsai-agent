import Foundation
import Testing

@testable import AgentUI

/// The on-screen list is the one the tools read, and every change is handed on to be saved.
@MainActor
struct WorkingFolderListTests {
    @Test func addsEachFolderOnceMovesTheMainOneAndKeepsAtLeastOne() {
        var saved: [[String]] = []
        let list = WorkingFolderList([URL(fileURLWithPath: "/Users/a/work")]) { saved.append($0.map(\.path)) }
        list.add(URL(fileURLWithPath: "/Users/a/Desktop/"))
        list.add(URL(fileURLWithPath: "/Users/a/Desktop"))
        list.makeMain(URL(fileURLWithPath: "/Users/a/Desktop"))
        list.remove(URL(fileURLWithPath: "/Users/a/work"))
        list.remove(URL(fileURLWithPath: "/Users/a/Desktop"))
        #expect(list.folders.map(\.path) == ["/Users/a/Desktop"])
        #expect(saved == [["/Users/a/work", "/Users/a/Desktop"], ["/Users/a/Desktop", "/Users/a/work"], ["/Users/a/Desktop"]])
    }
}
