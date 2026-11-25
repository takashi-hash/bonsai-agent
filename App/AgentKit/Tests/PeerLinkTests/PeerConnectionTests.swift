import CryptoKit
import Foundation
import Testing

@testable import PeerLink

/// Messages and files over one channel: the session rules, copies, and sequence numbers.
struct PeerConnectionTests {
    /// A request carries its files in chunks; they land in the session's folder. The result comes
    /// back in the session the request opened.
    @Test func aRequestArrivesWithItsFilesAndTheResultComesBackInItsSession() async throws {
        let test = try Pair()
        let big = Data((0..<150_000).map { UInt8($0 % 251) })
        let files = [try test.folder.file("outbox/表.csv", big), try test.folder.file("outbox/empty.txt", Data())]
        let session = UUID()

        try await test.a.send(PeerMessage(.request(text: "まとめて")), in: session, files: files)
        let request = try #require(try await test.b.receive(savingFilesWith: test.writer))

        #expect(request.session == session && request.message.body == .request(text: "まとめて"))
        #expect(request.files.map(\.lastPathComponent) == ["表.csv", "empty.txt"])
        #expect(request.files.allSatisfy { $0.deletingLastPathComponent().standardizedFileURL == test.writer.folder(for: session).standardizedFileURL })
        #expect(try Data(contentsOf: request.files[0]) == big)

        let result = PeerMessage(.result(text: "できました"))
        try await test.b.send(result, in: session)
        #expect(try await test.a.receive(savingFilesWith: test.writer)?.message == result)
    }

    /// A message sent again (same id, after a lost ack) comes as a copy without its files (they are
    /// skipped), so the receiver can ack it again; the next new message comes through. So does a
    /// message sent again after the receiver restarted and opened the session with what it kept.
    @Test func aResentMessageComesAsACopyWithoutItsFiles() async throws {
        let test = try Pair()
        let file = try test.folder.file("outbox/a.txt", Data("abc".utf8))
        let session = UUID()
        let request = PeerMessage(.request(text: "依頼"))

        try await test.a.send(request, in: session, files: [file])
        try await test.a.send(request, in: session, files: [file])
        try await test.a.send(PeerMessage(.cancel), in: session)

        let first = try #require(try await test.b.receive(savingFilesWith: test.writer))
        let copy = try #require(try await test.b.receive(savingFilesWith: test.writer))
        #expect(first.message == request && !first.isCopy && first.files.count == 1)
        #expect(copy.message == request && copy.isCopy && copy.files.isEmpty)
        #expect(try await test.b.receive(savingFilesWith: test.writer)?.message.body == .cancel)
        #expect(test.folder.names("received/\(ReceivedFileWriter.shortID(session))") == ["a.txt"])

        let restarted = try Pair()
        restarted.booksOnB.open(session, with: restarted.macA.asPeer, kept: [request.id])
        try await restarted.a.send(request, in: session)
        try await restarted.a.send(PeerMessage(.cancel), in: session)
        #expect(try await restarted.b.receive(savingFilesWith: restarted.writer)?.isCopy == true)
        #expect(try await restarted.b.receive(savingFilesWith: restarted.writer)?.message.body == .cancel)
    }

    /// A send that fails after its message went out (here the file shrank before its chunks were
    /// read) closes the connection, so the other side is not left waiting for chunks, and nothing of
    /// the file stays there.
    @Test func aSendThatFailsPartwayEndsTheConnection() async throws {
        let test = try Pair { folder in
            let handle = try? FileHandle(forWritingTo: folder.appending(path: "outbox/big.bin"))
            try? handle?.truncate(atOffset: 10)
            try? handle?.close()
        }
        let file = try test.folder.file("outbox/big.bin", Data(count: 100_000))
        let session = UUID()

        await #expect(throws: PeerLinkError.sizeMismatch("big.bin")) {
            try await test.a.send(PeerMessage(.request(text: "依頼")), in: session, files: [file])
        }
        await #expect(throws: PeerLinkError.closed) { try await test.b.receive(savingFilesWith: test.writer) }
        #expect(test.folder.names("received/\(ReceivedFileWriter.shortID(session))").isEmpty)
    }

    /// A frame with a number already used (repeated or older) ends the connection.
    @Test(arguments: [2, 1] as [UInt64])
    func aRepeatedOrOldSequenceNumberIsRefused(_ last: UInt64) async throws {
        let test = try Pair()
        let session = UUID()
        for sequence in [1, 2, last] {
            let body: PeerMessage.Body = sequence == 1 ? .request(text: "依頼") : .progress(.working)
            try await test.rawA.send(WireFormat.encode(Envelope(session: session, sequence: sequence, content: .message(PeerMessage(body), files: []))))
        }

        _ = try await test.b.receive(savingFilesWith: test.writer)
        _ = try await test.b.receive(savingFilesWith: test.writer)
        await #expect(throws: PeerLinkError.unexpectedSequence(expected: 3, received: last)) {
            try await test.b.receive(savingFilesWith: test.writer)
        }
    }

    /// Only a request opens a session, only one request goes in a session, a file's chunks stay in
    /// their message's session, and a session shared with one Mac is unknown to every other Mac.
    @Test func messagesOutsideTheSessionsThisMacSharesAreRefused() async throws {
        let unopened = try Pair()
        try await unopened.a.send(PeerMessage(.result(text: "頼まれていない結果")), in: UUID())
        await #expect(throws: PeerLinkError.unknownSession) { try await unopened.b.receive(savingFilesWith: unopened.writer) }

        let twice = try Pair()
        let session = UUID()
        try await twice.a.send(PeerMessage(.request(text: "1 つ目")), in: session)
        try await twice.a.send(PeerMessage(.request(text: "2 つ目")), in: session)
        _ = try await twice.b.receive(savingFilesWith: twice.writer)
        await #expect(throws: PeerLinkError.sessionInUse) { try await twice.b.receive(savingFilesWith: twice.writer) }

        let strayChunk = try Pair()
        let bytes = Data("a".utf8)
        let file = FileInfo(name: "a.txt", size: 1, sha256: FileInfo.hex(SHA256.hash(data: bytes)))
        try await strayChunk.rawA.send(
            WireFormat.encode(Envelope(session: session, sequence: 1, content: .message(PeerMessage(.request(text: "依頼")), files: [file]))))
        try await strayChunk.rawA.send(
            WireFormat.encode(Envelope(session: UUID(), sequence: 2, content: .chunk(.init(file: 0, offset: 0, bytes: bytes)))))
        await #expect(throws: PeerLinkError.malformedMessage("ファイルの断片が別の依頼のものです")) {
            try await strayChunk.b.receive(savingFilesWith: strayChunk.writer)
        }

        let other = try TestMac("Mac C")
        try twice.macB.pair(with: other)
        try other.pair(with: twice.macB)
        let (fromC, toB) = other.channel(to: twice.macB)
        let c = try PeerConnection(channel: fromC, peer: twice.macB.asPeer, sessions: SessionBook())
        let bFromC = try PeerConnection(channel: toB, peer: other.asPeer, sessions: twice.booksOnB)
        try await c.send(PeerMessage(.cancel), in: session)
        await #expect(throws: PeerLinkError.unknownSession) { try await bFromC.receive(savingFilesWith: twice.writer) }
    }
}

/// Mac A and Mac B, paired, with a connection each way over one in-memory channel.
private struct Pair {
    let macA: TestMac
    let macB: TestMac
    let a: PeerConnection
    let b: PeerConnection
    /// A's end of the channel, for writing frames by hand.
    let rawA: InMemoryPeerChannel
    let booksOnB = SessionBook()
    let folder: TemporaryFolder
    let writer: ReceivedFileWriter

    /// `beforeFirstSendFromA` runs (with the test folder) just before A's first frame goes out.
    init(beforeFirstSendFromA: @escaping @Sendable (URL) -> Void = { _ in }) throws {
        macA = try TestMac("Mac A")
        macB = try TestMac("Mac B")
        try macA.pair(with: macB)
        try macB.pair(with: macA)
        folder = try TemporaryFolder()
        writer = ReceivedFileWriter(folder: folder.url, reserve: 0)
        let (fromA, fromB) = macA.channel(to: macB)
        rawA = fromA
        let url = folder.url
        let hooked = HookedChannel(fromA) { beforeFirstSendFromA(url) }
        a = try PeerConnection(channel: hooked, peer: macB.asPeer, sessions: SessionBook())
        b = try PeerConnection(channel: fromB, peer: macA.asPeer, sessions: booksOnB)
    }
}
