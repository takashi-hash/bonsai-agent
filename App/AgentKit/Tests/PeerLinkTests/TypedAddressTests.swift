import Network
import Testing

@testable import PeerLink

/// Reading the "IP アドレス:ポート" a person types when Bonjour cannot find the other Mac.
struct TypedAddressTests {
    @Test(arguments: [
        (" 192.168.1.5:52341 ", NWEndpoint.hostPort(host: "192.168.1.5", port: 52341)),
        ("mac-mini.local:52341", .hostPort(host: "mac-mini.local", port: 52341)),
        ("[fe80::1]:52341", .hostPort(host: "fe80::1", port: 52341)),
    ])
    func aHostAndAPortAreRead(typed: String, endpoint: NWEndpoint) {
        #expect(TypedAddress.endpoint(typed) == endpoint)
    }

    /// No port, a port out of range, and IPv6 without brackets (its last group looks like a port).
    @Test(arguments: ["192.168.1.5", "192.168.1.5:0", "192.168.1.5:70000", "fe80::1:52341", ":52341"])
    func anythingElseIsRefused(typed: String) {
        #expect(TypedAddress.endpoint(typed) == nil)
    }
}
