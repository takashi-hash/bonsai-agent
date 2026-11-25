import Foundation
import Network

/// Finds other Macs' listeners over Bonjour, on the local network and over peer-to-peer Wi-Fi. A
/// result says nothing about which Mac it is (they all share one name, this Mac's own included);
/// that is known only after connecting, by key.
public enum PeerBrowser {
    /// Starts browsing: the endpoints found so far, again each time they change. Ends with
    /// `localNetworkDenied` when macOS does not let the app browse; browsing stops once the
    /// stream is no longer read.
    public static func endpoints() -> AsyncThrowingStream<[NWEndpoint], any Error> {
        let parameters = NWParameters()
        parameters.includePeerToPeer = true
        let browser = NWBrowser(for: .bonjour(type: PeerListener.serviceType, domain: nil), using: parameters)
        let (endpoints, continuation) = AsyncThrowingStream.makeStream(of: [NWEndpoint].self)
        browser.browseResultsChangedHandler = { results, _ in
            continuation.yield(results.map(\.endpoint))
        }
        browser.stateUpdateHandler = { state in
            switch state {
            case .failed(let error):
                continuation.finish(throwing: PeerLinkError(error))
            case .waiting(let error) where PeerLinkError(error) == .localNetworkDenied:
                continuation.finish(throwing: PeerLinkError.localNetworkDenied)
            case .cancelled:
                continuation.finish()
            default:
                // Waiting for another reason (no network yet) recovers by itself.
                break
            }
        }
        continuation.onTermination = { _ in browser.cancel() }
        browser.start(queue: DispatchQueue(label: "PeerLink browser"))
        return endpoints
    }
}
