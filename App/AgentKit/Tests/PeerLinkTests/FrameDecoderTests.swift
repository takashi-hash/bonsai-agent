import Foundation
import Testing

@testable import PeerLink

/// Cutting the network's byte stream into frames, and refusing frames over the size limit.
struct FrameDecoderTests {
    /// However the network cuts the bytes, the same frames come out whole and in order.
    @Test func framesComeOutWholeHoweverTheBytesArrive() throws {
        let frames = [Data("first".utf8), Data(), Data(repeating: 7, count: 70_000)]
        let stream = try frames.reduce(Data()) { $0 + (try FrameDecoder.encode($1)) }

        for cut in [1, 3, 4, 1_000, stream.count] {
            var decoder = FrameDecoder()
            var decoded: [Data] = []
            for start in stride(from: 0, to: stream.count, by: cut) {
                decoder.append(stream.subdata(in: start..<min(start + cut, stream.count)))
                while let frame = try decoder.next() { decoded.append(frame) }
            }
            #expect(decoded == frames, "cut every \(cut) bytes")
        }
    }

    /// A length over the limit is refused as soon as it is read, before its bytes are waited for;
    /// sending one is refused too.
    @Test func framesOverTheLimitAreRefused() throws {
        var decoder = FrameDecoder()
        decoder.append(withUnsafeBytes(of: UInt32(PeerLimits.frameBytes + 1).bigEndian) { Data($0) })
        #expect(throws: PeerLinkError.messageTooLarge(PeerLimits.frameBytes + 1)) { try decoder.next() }

        #expect(throws: PeerLinkError.messageTooLarge(PeerLimits.frameBytes + 1)) {
            try FrameDecoder.encode(Data(count: PeerLimits.frameBytes + 1))
        }
    }
}
