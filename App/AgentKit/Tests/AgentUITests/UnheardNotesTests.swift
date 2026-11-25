import Foundation
import PeerLink
import Testing

@testable import AgentUI

/// What the model hears of a request sent to another Mac, once each: that it was sent, then how it
/// ended, with the received files as the model reads their paths. (The wording itself, with what
/// it escapes and cuts, is AskingNote's, tested in AgentCoreTests.)
struct UnheardNotesTests {
    static func session(_ state: AskingSession.State) -> AskingSession {
        AskingSession(
            peerID: "mac-b", peerName: "Studio", id: UUID(uuidString: "1A2B3C4D-0000-0000-0000-000000000000")!, task: "資料をまとめて",
            sentAt: .now, state: state)
    }

    @Test func theRequestIsHeardOnceThenItsEnding() {
        var session = Self.session(.progressing(.working))
        #expect(UnheardNotes.take(from: &session) == ["［ユーザーが Studio に依頼しました: 資料をまとめて］"])
        #expect(UnheardNotes.take(from: &session).isEmpty)

        session.state = .ended(.failure(.declined))
        #expect(UnheardNotes.take(from: &session) == ["［Studio への依頼は結果なしで終わりました: 相手が断りました］"])
        #expect(UnheardNotes.take(from: &session).isEmpty)
    }

    /// An ending that came before the next message is heard with the request, its files as paths
    /// in the session's received folder.
    @Test func aResultIsHeardWithTheRequestAndItsFilesAsPaths() {
        let file = URL(filePath: "/work/received/1a2b3c4d/報告.txt")
        var session = Self.session(.ended(.result(text: "まとめました", files: [file])))

        let notes = UnheardNotes.take(from: &session)

        #expect(notes.count == 2)
        #expect(notes.last?.contains("まとめました］\n［受け取ったファイル: received/1a2b3c4d/報告.txt］") == true)
    }
}
