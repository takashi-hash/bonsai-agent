import Foundation

/// The few DER (ASN.1) encodings that a self-signed certificate and a PKCS #12 container need.
/// It only writes: nothing in PeerLink parses DER (Security does that).
enum DER {
    static func sequence(_ items: [UInt8]...) -> [UInt8] { element(0x30, items.flatMap { $0 }) }

    static func set(_ items: [UInt8]...) -> [UInt8] { element(0x31, items.flatMap { $0 }) }

    /// A context-specific constructed element: `[n] EXPLICIT`.
    static func explicit(_ number: UInt8, _ content: [UInt8]) -> [UInt8] { element(0xa0 | number, content) }

    static func integer(_ value: Int) -> [UInt8] {
        integer(unsigned: withUnsafeBytes(of: UInt64(value).bigEndian, Array.init))
    }

    /// A non-negative integer from its big-endian bytes (leading zeros dropped, one added when the
    /// top bit would make it negative).
    static func integer(unsigned bytes: [UInt8]) -> [UInt8] {
        var digits = Array(bytes.drop { $0 == 0 })
        if digits.first.map({ $0 & 0x80 != 0 }) ?? true { digits.insert(0, at: 0) }
        return element(0x02, digits)
    }

    /// An object identifier from its dotted form ("1.2.840.10045.2.1").
    static func objectIdentifier(_ dotted: String) -> [UInt8] {
        let arcs = dotted.split(separator: ".").map { UInt64($0)! }
        var bytes = [UInt8(arcs[0] * 40 + arcs[1])]
        for arc in arcs.dropFirst(2) {
            var group = [UInt8(arc & 0x7f)]
            var rest = arc >> 7
            while rest > 0 {
                group.insert(UInt8(rest & 0x7f) | 0x80, at: 0)
                rest >>= 7
            }
            bytes += group
        }
        return element(0x06, bytes)
    }

    static func octetString(_ bytes: [UInt8]) -> [UInt8] { element(0x04, bytes) }

    /// A bit string of whole bytes (no unused bits).
    static func bitString(_ bytes: [UInt8]) -> [UInt8] { element(0x03, [0] + bytes) }

    static func utf8String(_ text: String) -> [UInt8] { element(0x0c, Array(text.utf8)) }

    /// UTCTime, for dates before 2050 (RFC 5280).
    static func utcTime(_ date: Date) -> [UInt8] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let text = String(
            format: "%02d%02d%02d%02d%02d%02dZ", parts.year! % 100, parts.month!, parts.day!, parts.hour!, parts.minute!,
            parts.second!)
        return element(0x17, Array(text.utf8))
    }

    /// GeneralizedTime from its text ("99991231235959Z", RFC 5280's "no expiry").
    static func generalizedTime(_ text: String) -> [UInt8] { element(0x18, Array(text.utf8)) }

    static let null: [UInt8] = [0x05, 0x00]

    static let `true`: [UInt8] = [0x01, 0x01, 0xff]

    private static func element(_ tag: UInt8, _ content: [UInt8]) -> [UInt8] {
        [tag] + length(content.count) + content
    }

    private static func length(_ count: Int) -> [UInt8] {
        guard count >= 0x80 else { return [UInt8(count)] }
        let bytes = withUnsafeBytes(of: UInt64(count).bigEndian, Array.init).drop { $0 == 0 }
        return [0x80 | UInt8(bytes.count)] + bytes
    }
}
