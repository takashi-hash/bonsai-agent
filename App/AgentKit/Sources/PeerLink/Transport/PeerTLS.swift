import Foundation
import Network
import Security

/// The TLS of every PeerLink connection: version 1.3 only (with (EC)DHE, so past sessions stay
/// secret), this Mac's self-signed certificate on both sides, no resumption and no tickets (so no
/// 0-RTT data), and a verify block that pins keys through PeerAdmission instead of trusting any
/// authority. The application protocol (ALPN) says what a connection is for, so the listener can
/// judge it in the handshake.
enum PeerTLS {
    /// What a connection is for, by the name of its application protocol: the one table of those
    /// names, which the dialer offers one of, and by which the listener judges and hands out what
    /// it accepts.
    enum ApplicationProtocol: String, CaseIterable, Sendable {
        /// A session with a paired Mac.
        case session = "bonsai-session/1"
        /// Pairing (PairingMessage).
        case pairing = "bonsai-pair/1"
    }

    /// What the other side showed in the handshake.
    struct Presented {
        /// The application protocol the two sides agreed on; nil when none, or one not in the table.
        let applicationProtocol: ApplicationProtocol?
        /// The common name of its certificate: only for naming a known Mac whose key changed.
        let deviceID: String
        let key: PeerKey
    }

    /// Parameters for a listener or connection that offers `protocols`. `refusal` judges the other
    /// side in the handshake; nil lets it in.
    static func parameters(
        identity: DeviceIdentity, protocols: [ApplicationProtocol], refusal: @escaping @Sendable (Presented) -> PeerLinkError?
    ) throws -> NWParameters {
        let tls = NWProtocolTLS.Options()
        let options = tls.securityProtocolOptions
        sec_protocol_options_set_local_identity(options, try identity.tlsIdentity())
        sec_protocol_options_set_min_tls_protocol_version(options, .TLSv13)
        sec_protocol_options_set_max_tls_protocol_version(options, .TLSv13)
        sec_protocol_options_set_tls_resumption_enabled(options, false)
        sec_protocol_options_set_tls_tickets_enabled(options, false)
        sec_protocol_options_set_peer_authentication_required(options, true)
        for name in protocols { sec_protocol_options_add_tls_application_protocol(options, name.rawValue) }
        sec_protocol_options_set_verify_block(
            options,
            { metadata, trust, complete in
                complete(presented(metadata, trust).map { refusal($0) == nil } ?? false)
            }, verifyQueue)
        let tcp = NWProtocolTCP.Options()
        // A request can wait minutes for its answer; notice a Mac that went to sleep or away.
        tcp.enableKeepalive = true
        tcp.keepaliveIdle = 60
        let parameters = NWParameters(tls: tls, tcp: tcp)
        parameters.includePeerToPeer = true
        return parameters
    }

    /// The key the other side proved, read from a connection whose handshake finished.
    static func remoteKey(of connection: NWConnection) -> PeerKey? {
        guard let metadata = tlsMetadata(connection) else { return nil }
        let chain = CertificateChain()
        _ = sec_protocol_metadata_access_peer_certificate_chain(metadata) { chain.add(sec_certificate_copy_ref($0).takeRetainedValue()) }
        return chain.leaf.flatMap { try? PeerKey(certificate: $0) }
    }

    /// The application protocol of a connection whose handshake finished.
    static func applicationProtocol(of connection: NWConnection) -> ApplicationProtocol? {
        tlsMetadata(connection).flatMap(applicationProtocol)
    }

    private static let verifyQueue = DispatchQueue(label: "PeerLink TLS verify")

    private static func tlsMetadata(_ connection: NWConnection) -> sec_protocol_metadata_t? {
        (connection.metadata(definition: NWProtocolTLS.definition) as? NWProtocolTLS.Metadata)?.securityProtocolMetadata
    }

    private static func applicationProtocol(_ metadata: sec_protocol_metadata_t) -> ApplicationProtocol? {
        guard let name = sec_protocol_metadata_copy_negotiated_protocol(metadata) else { return nil }
        defer { free(UnsafeMutablePointer(mutating: name)) }
        return ApplicationProtocol(rawValue: String(cString: name))
    }

    private static func presented(_ metadata: sec_protocol_metadata_t, _ trust: sec_trust_t) -> Presented? {
        let secTrust = sec_trust_copy_ref(trust).takeRetainedValue()
        guard let leaf = (SecTrustCopyCertificateChain(secTrust) as? [SecCertificate])?.first,
            let key = try? PeerKey(certificate: leaf)
        else { return nil }
        return Presented(
            applicationProtocol: applicationProtocol(metadata),
            deviceID: SecCertificateCopySubjectSummary(leaf) as String? ?? "", key: key)
    }

    /// Collects the certificates that the metadata hands out one by one.
    private final class CertificateChain: @unchecked Sendable {
        private(set) var leaf: SecCertificate?

        func add(_ certificate: SecCertificate) {
            if leaf == nil { leaf = certificate }
        }
    }
}
