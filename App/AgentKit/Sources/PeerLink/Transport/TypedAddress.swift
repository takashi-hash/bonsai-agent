import Darwin
import Foundation
import Network

/// The address a person types to reach another Mac when Bonjour cannot find it
/// ("192.168.1.5:52341"), and this Mac's own, to show for typing on the other one.
public enum TypedAddress {
    /// The endpoint in `text`: a host (an IPv4 address, a name, or an IPv6 address in brackets), a
    /// colon and a port. Nil when it is not that.
    public static func endpoint(_ text: String) -> NWEndpoint? {
        let text = text.trimmingCharacters(in: .whitespaces)
        guard let colon = text.lastIndex(of: ":"), let number = UInt16(text[text.index(after: colon)...]), number > 0,
            let port = NWEndpoint.Port(rawValue: number)
        else { return nil }
        var host = String(text[..<colon])
        if host.hasPrefix("["), host.hasSuffix("]") {
            host = String(host.dropFirst().dropLast())
        } else if host.contains(":") {
            // An IPv6 address without brackets: its last group cannot be told from the port.
            return nil
        }
        guard !host.isEmpty, !host.contains(where: \.isWhitespace) else { return nil }
        return .hostPort(host: NWEndpoint.Host(host), port: port)
    }

    /// This Mac's IPv4 addresses with `port`, as `endpoint` reads them: every network interface
    /// that is up, loopback aside (a cable between two Macs has a 169.254 address of its own).
    public static func thisMac(port: UInt16) -> [String] {
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0 else { return [] }
        defer { freeifaddrs(first) }
        var addresses: [String] = []
        for interface in sequence(first: first, next: { $0?.pointee.ifa_next }).compactMap({ $0?.pointee }) {
            let flags = Int32(interface.ifa_flags)
            guard flags & IFF_UP != 0, flags & IFF_RUNNING != 0, flags & IFF_LOOPBACK == 0,
                let address = interface.ifa_addr, address.pointee.sa_family == sa_family_t(AF_INET)
            else { continue }
            var text = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
            var inet = address.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee.sin_addr }
            guard inet_ntop(AF_INET, &inet, &text, socklen_t(text.count)) != nil else { continue }
            addresses.append("\(String(decoding: text.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)):\(port)")
        }
        return addresses
    }
}
