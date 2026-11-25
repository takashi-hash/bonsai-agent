import AgentCore
import Foundation
import PeerLink
import Testing

@testable import AgentUI

/// What the model hears of a request sent to another Mac, once each: that it was sent, then how it
/// ended, with the received files as the model reads their paths. (The wording and the order are
/// AskingNote's, tested in AgentCoreTests.)
struct UnheardNotesTests {
    static func session(_ state: AskingSession.State) -> AskingSession {
        AskingSession(
            peerID: "mac-b", peerName: "Studio", id: UUID(uuidString: "1A2B3C4D-0000-0000-0000-000000000000")!, task: "資料をまとめて",
            sentAt: .now, state: state)
    }

    /// The tools' rule, as the app gives it: relative inside the main working folder.
    static func shown(_ file: URL) -> String {
        String(file.path.dropFirst("/work/".count))
    }

    @Test func theRequestIsHeardOnceThenItsEnding() {
        var session = Self.session(.progressing(.working))
        #expect(UnheardNotes.take(from: &session, shown: Self.shown) == ["［ユーザーが Studio に依頼しました: 資料をまとめて］"])
        #expect(UnheardNotes.take(from: &session, shown: Self.shown).isEmpty)

        session.state = .ended(.failure(.declined))
        #expect(UnheardNotes.take(from: &session, shown: Self.shown) == [AskingNote.failure(of: "Studio", reason: .declined)])
        #expect(UnheardNotes.take(from: &session, shown: Self.shown).isEmpty)
    }

    /// An ending that came before the next message is heard with the request, its files as the
    /// tools name them.
    @Test func aResultIsHeardWithTheRequestAndItsFilesAsPaths() {
        let file = URL(filePath: "/work/received/1a2b3c4d/報告.txt")
        var session = Self.session(.ended(.result(text: "まとめました", files: [file])))

        let notes = UnheardNotes.take(from: &session, shown: Self.shown)

        #expect(notes.count == 2)
        #expect(notes.last?.contains("まとめました］\n［受け取ったファイル: received/1a2b3c4d/報告.txt］") == true)
    }

    /// The agent's request is never told as sent; how it ended, when that comes too late for its
    /// call, names the Mac by the handle the agent asked it by.
    @Test func theAgentsRequestIsToldOnlyHowItEndedByItsHandle() {
        var session = Self.session(.ended(.failure(.busy)))
        session.byAgent = true
        session.told = .request
        session.handle = "mac:Studio-2"

        #expect(UnheardNotes.take(from: &session, shown: Self.shown) == [AskingNote.failure(of: "mac:Studio-2", reason: .busy)])
        #expect(session.told == .ending)
    }
}
