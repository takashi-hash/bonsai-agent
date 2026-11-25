import Foundation

/// The frames of a byte stream: each is a 4-byte big-endian length, then that many bytes. The
/// decoder takes the bytes as the network delivers them (any cut) and hands out whole frames; a
/// length over PeerLimits.frameBytes is refused before anything is kept for it.
struct FrameDecoder {
    private var buffer = Data()

    /// `frame` with its length in front; refused when it is over the limit, as the other side would.
    static func encode(_ frame: Data) throws -> Data {
        guard frame.count <= PeerLimits.frameBytes else { throw PeerLinkError.messageTooLarge(frame.count) }
        return withUnsafeBytes(of: UInt32(frame.count).bigEndian) { Data($0) } + frame
    }

    mutating func append(_ bytes: Data) {
        buffer.append(bytes)
    }

    /// The next whole frame, or nil when more bytes are needed.
    mutating func next() throws -> Data? {
        guard buffer.count >= 4 else { return nil }
        let length = buffer.prefix(4).reduce(0) { $0 << 8 | Int($1) }
        guard length <= PeerLimits.frameBytes else { throw PeerLinkError.messageTooLarge(length) }
        guard buffer.count >= 4 + length else { return nil }
        let frame = Data(buffer.dropFirst(4).prefix(length))
        buffer = Data(buffer.dropFirst(4 + length))
        return frame
    }
}
