import Foundation

extension ToolArguments.Value {
    /// The value as one line: a string as it is, a number or boolean as text, an array or object as
    /// compact JSON with its keys in order, null as "null". For the confirmation card and the eval checks.
    public var text: String {
        switch self {
        case .string(let value): value
        case .integer(let value): "\(value)"
        case .number(let value): "\(value)"
        case .boolean(let value): "\(value)"
        case .null: "null"
        case .array, .object: json
        }
    }

    private var json: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return (try? encoder.encode(self)).map { String(decoding: $0, as: UTF8.self) } ?? ""
    }
}
