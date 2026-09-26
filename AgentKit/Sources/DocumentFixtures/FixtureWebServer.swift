import Foundation
import Network

/// Serves a folder over HTTP on this Mac only (127.0.0.1, a free port), so tests and evals open web
/// pages without the internet and get the same pages every time:
/// http://127.0.0.1:port/shop/index.html is folder/shop/index.html. Any method gets the file at the
/// path (a form's POST gets its target page). Paths under `/never-answers` get no answer at all,
/// like a site that is down.
public final class FixtureWebServer: @unchecked Sendable {
    /// http://127.0.0.1:port, without a slash at the end.
    public let baseURL: String
    private let listener: NWListener
    private let folder: URL
    private let queue = DispatchQueue(label: "FixtureWebServer")

    public static func start(serving folder: URL) async throws -> FixtureWebServer {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        let listener = try NWListener(using: parameters)
        let port = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<UInt16, Error>) in
            listener.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    listener.stateUpdateHandler = nil
                    continuation.resume(returning: listener.port?.rawValue ?? 0)
                case .failed(let error):
                    listener.stateUpdateHandler = nil
                    continuation.resume(throwing: error)
                default:
                    break
                }
            }
            listener.newConnectionHandler = { _ in }
            listener.start(queue: DispatchQueue(label: "FixtureWebServer.start"))
        }
        return FixtureWebServer(listener: listener, folder: folder, port: port)
    }

    private init(listener: NWListener, folder: URL, port: UInt16) {
        self.listener = listener
        self.folder = folder
        self.baseURL = "http://127.0.0.1:\(port)"
        listener.newConnectionHandler = { [weak self] connection in self?.serve(connection) }
    }

    public func stop() {
        listener.cancel()
    }

    private func serve(_ connection: NWConnection) {
        connection.start(queue: queue)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] data, _, _, _ in
            guard let self else { return connection.cancel() }
            let request = data ?? Data()
            if String(decoding: request.prefix(64), as: UTF8.self).contains(" /never-answers") { return }
            let response = self.response(to: request)
            connection.send(content: response, completion: .contentProcessed { _ in connection.cancel() })
        }
    }

    /// Reads the path from the request line ("GET /shop/index.html?q=x HTTP/1.1").
    private func response(to request: Data) -> Data {
        let line = String(decoding: request.prefix { $0 != 13 && $0 != 10 }, as: UTF8.self)
        let target = line.split(separator: " ").dropFirst().first.map(String.init) ?? "/"
        var path = (target.split(separator: "?").first.map(String.init) ?? "/").removingPercentEncoding ?? "/"
        if path.hasSuffix("/") { path += "index.html" }
        guard !path.contains(".."), let body = try? Data(contentsOf: folder.appending(path: path)) else {
            return Self.response(status: "404 Not Found", body: Data("not found".utf8))
        }
        return Self.response(status: "200 OK", body: body)
    }

    private static func response(status: String, body: Data) -> Data {
        let head = "HTTP/1.1 \(status)\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n"
        return Data(head.utf8) + body
    }
}
