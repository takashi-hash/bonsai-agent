import Foundation

/// The JSON-RPC 2.0 messages MCP is made of, one per line. A request carries an id and gets a
/// response with the same id; a notification has none. Ours are numbered; a server's (it may
/// ask `ping`) may be numbers or strings and are echoed back as they came.
enum JSONRPC {
    static let version = "2.0"
    /// The error code for a request we do not serve.
    static let methodNotFound = -32601

    /// A message id.
    enum ID: Codable, Hashable, Sendable {
        case number(Int)
        case string(String)

        init(from decoder: any Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let number = try? container.decode(Int.self) {
                self = .number(number)
            } else {
                self = .string(try container.decode(String.self))
            }
        }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            switch self {
            case .number(let number): try container.encode(number)
            case .string(let string): try container.encode(string)
            }
        }
    }

    struct Request<Params: Encodable>: Encodable {
        let jsonrpc = version
        let id: ID
        let method: String
        let params: Params
    }

    struct Notification<Params: Encodable>: Encodable {
        let jsonrpc = version
        let method: String
        let params: Params?
    }

    /// Our answer to a server's request.
    struct Response<Result: Encodable>: Encodable {
        let jsonrpc = version
        let id: ID
        let result: Result
    }

    struct ErrorResponse: Encodable {
        let jsonrpc = version
        let id: ID
        let error: ErrorObject
    }

    struct ErrorObject: Codable, Sendable {
        let code: Int
        let message: String
    }

    /// What every incoming line is read as first: enough to tell a response (an id, no method),
    /// a request from the server (both) and a notification (a method, no id) apart.
    struct Head: Decodable {
        let id: ID?
        let method: String?
    }

    /// A response, its result read as what the request expects.
    struct Reply<Result: Decodable>: Decodable {
        let result: Result?
        let error: ErrorObject?
    }
}
