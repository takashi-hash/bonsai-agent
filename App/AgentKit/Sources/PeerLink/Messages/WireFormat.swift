import Foundation

/// The JSON of a session frame, shaped like an A2A message:
///
///     {"version": 1, "contextId": "<session>", "messageId": "<uuid>", "sequence": 3, "kind": "request",
///      "parts": [{"kind": "text", "text": "…"}, {"kind": "file", "file": {"name": "…", "size": 12, "sha256": "…"}}]}
///
/// with, by kind, `state` (progress), `reason` (failure), `replyTo` (ack) or `chunk` (file bytes,
/// base64). Decoding refuses a frame over PeerLimits.frameBytes, then any other version (checked
/// before the rest is read, so a newer Mac's new kinds read as a version problem), then fields that
/// do not fit the kind.
enum WireFormat {
    static let version = 1

    static func encode(_ envelope: Envelope) throws -> Data {
        try JSONEncoder().encode(Wire(envelope))
    }

    static func decode(_ frame: Data) throws -> Envelope {
        guard frame.count <= PeerLimits.frameBytes else { throw PeerLinkError.messageTooLarge(frame.count) }
        do {
            let version = try JSONDecoder().decode(VersionOnly.self, from: frame).version
            guard version == Self.version else { throw PeerLinkError.unsupportedVersion(version) }
            return try JSONDecoder().decode(Wire.self, from: frame).envelope()
        } catch let error as PeerLinkError {
            throw error
        } catch {
            throw PeerLinkError.malformedMessage("JSON が形に合いません")
        }
    }

    private struct VersionOnly: Decodable {
        let version: Int
    }

    private enum Kind: String, Codable {
        case request, progress, result, failure, cancel, ack, chunk
    }

    /// A2A's part: text, or a file's description (its bytes follow in chunks).
    private struct Part: Codable {
        var kind: String
        var text: String?
        var file: FileInfo?
    }

    private struct Chunk: Codable {
        var file: Int
        var offset: Int64
        var bytes: Data
    }

    private struct Wire: Codable {
        var version = WireFormat.version
        var contextId: UUID
        var messageId: UUID
        var sequence: UInt64
        var kind: Kind
        var parts: [Part]?
        var state: PeerMessage.TaskState?
        var reason: PeerMessage.FailureReason?
        var replyTo: UUID?
        var chunk: Chunk?

        init(_ envelope: Envelope) {
            contextId = envelope.session
            sequence = envelope.sequence
            switch envelope.content {
            case .chunk(let chunk):
                messageId = UUID()
                kind = .chunk
                self.chunk = Chunk(file: chunk.file, offset: chunk.offset, bytes: chunk.bytes)
            case .message(let message, let files):
                messageId = message.id
                let fileParts = files.map { Part(kind: "file", file: $0) }
                switch message.body {
                case .request(let text):
                    kind = .request
                    parts = [Part(kind: "text", text: text)] + fileParts
                case .result(let text):
                    kind = .result
                    parts = [Part(kind: "text", text: text)] + fileParts
                case .progress(let state):
                    kind = .progress
                    self.state = state
                case .failure(let reason):
                    kind = .failure
                    self.reason = reason
                case .cancel:
                    kind = .cancel
                case .ack(let id):
                    kind = .ack
                    replyTo = id
                }
            }
        }

        func envelope() throws -> Envelope {
            Envelope(session: contextId, sequence: sequence, content: try content())
        }

        private func content() throws -> Envelope.Content {
            func message(_ body: PeerMessage.Body, files: [FileInfo] = []) -> Envelope.Content {
                .message(PeerMessage(id: messageId, body), files: files)
            }
            switch kind {
            case .request:
                let (text, files) = try textAndFiles()
                return message(.request(text: text), files: files)
            case .result:
                let (text, files) = try textAndFiles()
                return message(.result(text: text), files: files)
            case .progress: return message(.progress(try required(state, "state")))
            case .failure: return message(.failure(try required(reason, "reason")))
            case .cancel: return message(.cancel)
            case .ack: return message(.ack(try required(replyTo, "replyTo")))
            case .chunk:
                let chunk = try required(chunk, "chunk")
                guard chunk.file >= 0, chunk.offset >= 0, (1...PeerLimits.chunkBytes).contains(chunk.bytes.count) else {
                    throw PeerLinkError.malformedMessage("ファイルの断片の位置か大きさが違います")
                }
                return .chunk(Envelope.Chunk(file: chunk.file, offset: chunk.offset, bytes: chunk.bytes))
            }
        }

        /// A request's or result's parts: exactly one text, any number of files up to the limit, nothing else.
        private func textAndFiles() throws -> (String, [FileInfo]) {
            var texts: [String] = []
            var files: [FileInfo] = []
            for part in parts ?? [] {
                switch (part.kind, part.text, part.file) {
                case ("text", let text?, nil): texts.append(text)
                case ("file", nil, let file?): files.append(file)
                default: throw PeerLinkError.malformedMessage("知らない種類の部分があります")
                }
            }
            guard texts.count == 1 else { throw PeerLinkError.malformedMessage("本文がちょうど 1 つではありません") }
            guard files.count <= PeerLimits.filesPerMessage else { throw PeerLinkError.tooManyFiles(files.count) }
            guard files.allSatisfy(\.isWellFormed) else { throw PeerLinkError.malformedMessage("ファイルの大きさか SHA-256 が読めません") }
            return (texts[0], files)
        }

        private func required<Value>(_ value: Value?, _ field: String) throws -> Value {
            guard let value else { throw PeerLinkError.malformedMessage("\(kind.rawValue) に \(field) がありません") }
            return value
        }
    }
}
