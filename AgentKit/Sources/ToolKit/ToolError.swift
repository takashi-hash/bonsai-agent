public enum ToolError: Error, Equatable, CustomStringConvertible {
    case missingArgument(String)
    case wrongType(argument: String, expected: ToolParameter.Kind)
    case invalidDefinition(String)

    public var description: String {
        switch self {
        case .missingArgument(let name):
            "引数 \(name) がありません"
        case .wrongType(let name, let expected):
            "引数 \(name) の型が違います（\(expected.rawValue) が必要です）"
        case .invalidDefinition(let reason):
            "ツールの定義が正しくありません: \(reason)"
        }
    }
}
