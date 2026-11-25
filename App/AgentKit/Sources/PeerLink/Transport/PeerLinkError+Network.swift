import Network
import Security

extension PeerLinkError {
    /// Network.framework's error, with its own case for the two the person can act on: the other
    /// side turning this one away in the handshake (its TLS alert), and macOS's local network
    /// privacy refusing (Bonjour's "policy denied").
    init(_ error: NWError) {
        let refusals = [errSSLPeerBadCert, errSSLPeerCertUnknown, errSSLCertificateRequired].map { OSStatus($0) }
        switch error {
        case .tls(let status) where refusals.contains(status): self = .refusedByPeer
        case .dns(let status) where Int(status) == kDNSServiceErr_PolicyDenied: self = .localNetworkDenied
        default: self = .connectionFailed(error.localizedDescription)
        }
    }
}
