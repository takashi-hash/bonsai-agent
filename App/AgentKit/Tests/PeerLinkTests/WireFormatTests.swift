import Foundation
import Testing

@testable import PeerLink

private let session = UUID(uuidString: "11111111-2222-3333-4444-555555555555")!
private let id = UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")!
private let sha = String(repeating: "ab", count: 32)

/// The JSON two Macs exchange: its A2A-like shape, and what is refused before anything acts on it.
struct WireFormatTests {
    /// What another Mac writes, field by field, reads as the message it means.
    @Test func aFrameWrittenByAnotherMacReadsAsItsMessage() throws {
        let frame = """
            {"version": 1, "contextId": "\(session)", "messageId": "\(id)", "sequence": 1, "kind": "request",
             "parts": [{"kind": "text", "text": "要約して"}, {"kind": "file", "file": {"name": "a.txt", "size": 3, "sha256": "\(sha)"}}]}
            """
        let envelope = try WireFormat.decode(Data(frame.utf8))

        #expect(
            envelope
                == Envelope(
                    session: session, sequence: 1,
                    content: .message(PeerMessage(id: id, .request(text: "要約して")), files: [FileInfo(name: "a.txt", size: 3, sha256: sha)])))
    }

    @Test(arguments: [
        Envelope.Content.message(PeerMessage(.request(text: "依頼")), files: [FileInfo(name: "表.xlsx", size: 10, sha256: sha)]),
        .message(PeerMessage(.progress(.working)), files: []),
        .message(PeerMessage(.result(text: "結果")), files: []),
        .message(PeerMessage(.failure(.declined)), files: []),
        .message(PeerMessage(.cancel), files: []),
        .message(PeerMessage(.ack(id)), files: []),
        .chunk(Envelope.Chunk(file: 1, offset: 65_536, bytes: Data([0, 1, 2]))),
    ])
    func everyKindReadsBackAsWritten(_ content: Envelope.Content) throws {
        let envelope = Envelope(session: session, sequence: 7, content: content)
        #expect(try WireFormat.decode(WireFormat.encode(envelope)) == envelope)
    }

    /// Another version is refused before its fields are read (a newer Mac's new kind reads as a
    /// version problem, not as a broken message); so is a frame over the size limit.
    @Test func anotherVersionAndAnOversizeFrameAreRefused() {
        let newer = #"{"version": 2, "contextId": "\#(session)", "kind": "handover"}"#
        #expect(throws: PeerLinkError.unsupportedVersion(2)) { try WireFormat.decode(Data(newer.utf8)) }

        let oversize = Data(count: PeerLimits.frameBytes + 1)
        #expect(throws: PeerLinkError.messageTooLarge(oversize.count)) { try WireFormat.decode(oversize) }
    }

    @Test(arguments: [
        // A progress without its state.
        #""kind": "progress""#,
        // A request with two texts, or with a part of an unknown kind.
        #""kind": "request", "parts": [{"kind": "text", "text": "a"}, {"kind": "text", "text": "b"}]"#,
        #""kind": "request", "parts": [{"kind": "text", "text": "a"}, {"kind": "image", "text": "b"}]"#,
        // A file whose hash is not 64 hex digits, or whose size is negative.
        #""kind": "result", "parts": [{"kind": "text", "text": "a"}, {"kind": "file", "file": {"name": "a", "size": 1, "sha256": "XYZ"}}]"#,
        #""kind": "result", "parts": [{"kind": "text", "text": "a"}, {"kind": "file", "file": {"name": "a", "size": -1, "sha256": "\#(sha)"}}]"#,
        // An empty chunk, and one at a negative offset.
        #""kind": "chunk", "chunk": {"file": 0, "offset": 0, "bytes": ""}"#,
        #""kind": "chunk", "chunk": {"file": 0, "offset": -1, "bytes": "AA=="}"#,
        // An unknown kind in this version.
        #""kind": "handover""#,
    ])
    func framesThatDoNotFitTheirKindAreRefused(_ fields: String) {
        let frame = #"{"version": 1, "contextId": "\#(session)", "messageId": "\#(id)", "sequence": 1, \#(fields)}"#
        let error = #expect(throws: PeerLinkError.self) { try WireFormat.decode(Data(frame.utf8)) }
        if case .malformedMessage = error {} else { Issue.record("malformedMessage のはずが \(String(describing: error))") }
    }
}
