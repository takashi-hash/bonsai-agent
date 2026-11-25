import Foundation
import PeerLink
import Testing

@testable import AgentUI

/// What each thing that happens to a request does to its conversation on the answering Mac: the
/// session's next state, the message that goes back, and the line the transcript gets.
struct RequestEventTests {
    typealias State = PeerSession.State

    static let reply = PeerReply(text: "答え", files: [URL(filePath: "/work/報告.txt")], shownAt: Date(timeIntervalSince1970: 0))
    /// The request's own folder, and a reply with a file in it and one outside it.
    static let ownFolder = URL(filePath: "/work/received/7c1e2a90/")
    static let mixed = PeerReply(
        text: "答え", files: [URL(filePath: "/work/received/7c1e2a90/表.csv"), URL(filePath: "/work/報告.txt")],
        shownAt: Date(timeIntervalSince1970: 0))
    /// A reply with one file more than a message may carry.
    static let many = PeerReply(
        text: "答え", files: (0...PeerLimits.filesPerMessage).map { URL(filePath: "/work/\($0).txt") }, shownAt: Date(timeIntervalSince1970: 0))
    /// What an answered session sent, waiting for its ack.
    static let answer = PeerMessage(.result(text: "答え"))

    /// A request conversation from Mac A in `state` (one that answered has sent `answer`).
    static func record(_ state: State) -> ConversationRecord {
        var transcript = ChatTranscript()
        transcript.addRequest("まとめて", from: "Mac A", files: [])
        let outgoing = state == .delivering ? PeerSession.Outgoing(message: answer, files: []) : nil
        return ConversationRecord(
            transcript: transcript,
            peer: PeerSession(
                peerID: "mac-a", peerName: "Mac A", id: UUID(), requestID: UUID(), state: state, outgoing: outgoing))
    }

    /// (from, event, to, what goes back, its files, the transcript's last line)
    static let moves: [(State, RequestEvent, State, PeerMessage.Body?, [URL], String)] = [
        (.running, .progressed(.working), .running, .progress(.working), [], "まとめて"),
        (.running, .answered(reply, returning: .afterConfirmation), .confirming(reply), nil, [], "まとめて"),
        (
            .running, .answered(mixed, returning: .atOnce(ownFolder: ownFolder)), .delivering, .result(text: "答え"), [mixed.files[0]],
            "確認せずに Mac A に送ります（添付 1 件）"
        ),
        (.running, .answered(reply, returning: .atOnce(ownFolder: ownFolder)), .delivering, .result(text: "答え"), [], "確認せずに Mac A に送ります"),
        (.running, .failed(notice: "エラー: 壊れた"), .delivering, .failure(.failed), [], "エラー: 壊れた"),
        (.running, .declined, .delivering, .failure(.declined), [], "断りました"),
        (.confirming(reply), .declined, .delivering, .failure(.declined), [], "断りました"),
        (.running, .canceled, .delivering, .failure(.canceled), [], "Mac A が依頼を取り消しました"),
        (.confirming(reply), .canceled, .delivering, .failure(.canceled), [], "Mac A が依頼を取り消しました"),
        (.confirming(reply), .timedOut, .delivering, .failure(.timedOut), [], "時間内に返事がなかったので、送らずに終えました"),
        (.confirming(reply), .sent, .delivering, .result(text: "答え"), reply.files, "Mac A に送ります"),
        (
            .confirming(many), .sent, .delivering, .result(text: "答え"), Array(many.files.prefix(PeerLimits.filesPerMessage)),
            "Mac A に送ります（ほか 1 件は多すぎて送れませんでした）"
        ),
        (.delivering, .acked(answer.id), .closed, nil, [], "Mac A に届きました"),
    ]

    @Test(arguments: moves)
    func anEventMovesTheSessionAndSaysWhatGoesBack(
        _ from: State, _ event: RequestEvent, _ to: State, _ goesBack: PeerMessage.Body?, _ files: [URL], _ line: String
    ) {
        var record = Self.record(from)
        #expect(event.apply(to: &record))
        #expect(record.peer?.state == to)
        #expect(record.peer?.outgoing?.message.body == goesBack)
        #expect(record.peer?.outgoing?.files ?? [] == files)
        #expect(record.transcript.messages.last?.text == line)
    }

    /// Once the answer went (or before there is one to send), a stop, 送る, or an ack of another
    /// message changes nothing.
    @Test(arguments: [
        (State.delivering, RequestEvent.declined),
        (.delivering, .acked(UUID())),
        (.closed, .canceled),
        (.running, .sent),
        (.running, .timedOut),
        (.confirming(reply), .progressed(.working)),
    ])
    func anEventThatDoesNotApplyChangesNothing(_ from: State, _ event: RequestEvent) {
        var record = Self.record(from)
        let before = record
        #expect(!event.apply(to: &record))
        #expect(record == before)
    }
}
