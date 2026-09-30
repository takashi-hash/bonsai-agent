import Foundation

/// A tool as its file (`Tools/<name>.md`) describes it: a fixed command line the agent may run with
/// the arguments it fills in, so a script or a command on this Mac becomes a tool without Swift.
/// A child agent gets it by naming it in its `tools`; the parent never has it. Running it is
/// CommandTools' business (the person is asked first unless the file says `confirm: no`).
///
///     ---
///     name: word-count
///     description: ファイルの行数と単語数を数える
///     command: /usr/bin/wc -lw {path}
///     parameters:
///       path: 数えるファイルのパス（作業フォルダからの相対か ~/ から）
///     confirm: no
///     timeout: 30
///     ---
///     （本文は任意。人向けのメモで、モデルには渡さない）
public struct ToolDefinition: DefinitionFile, Equatable {
    public static let kind = DefinitionKind.tool

    public struct Parameter: Sendable, Equatable {
        public let name: String
        /// One line for the model: what to pass.
        public let description: String

        public init(name: String, description: String) {
            self.name = name
            self.description = description
        }
    }

    public let name: String
    /// One line for the model: what the tool does.
    public let description: String
    /// The program (a full path, or a name found on the usual paths) and its arguments; "{name}"
    /// inside an argument stands for that parameter's value.
    public let command: [String]
    /// In file order; every one is required, and a string.
    public let parameters: [Parameter]
    /// Whether the person is asked (a card) before each run.
    public let confirms: Bool
    /// Seconds a run may take before it is stopped.
    public let timeout: Int
    public let file: URL

    public static let defaultTimeout = 60
    public static let longestTimeout = 600

    public init(name: String, description: String, command: [String], parameters: [Parameter], confirms: Bool, timeout: Int, file: URL) {
        self.name = name
        self.description = description
        self.command = command
        self.parameters = parameters
        self.confirms = confirms
        self.timeout = timeout
        self.file = file
    }

    /// The definition as its file is written (what `init(reading:file:)` reads); the options only
    /// when they differ from the defaults.
    public var fileText: String {
        var lines = ["---", "name: \(name)", "description: \(description)", "command: \(CommandSyntax.line(command))"]
        if !parameters.isEmpty {
            lines.append("parameters:")
            lines += parameters.map { "  \($0.name): \($0.description)" }
        }
        if !confirms { lines.append("confirm: no") }
        if timeout != Self.defaultTimeout { lines.append("timeout: \(timeout)") }
        lines += ["---", ""]
        return lines.joined(separator: "\n")
    }

    /// Reads a file's text; throws a `DefinitionError` saying what to fix.
    public init(reading text: String, file: URL) throws {
        let matter = try FrontMatter(text)
        try matter.checkKeys(allowed: ["name", "description", "command", "parameters", "confirm", "timeout"], maps: ["parameters"])
        let name = try matter.name()
        let description = try matter.description()
        let command = try CommandSyntax.command(matter)
        var parameters: [Parameter] = []
        for (key, value) in matter.map("parameters") {
            guard key.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }) else {
                throw DefinitionError("引数の名前「\(key)」は英数字・_・- だけにしてください")
            }
            guard !value.isEmpty else { throw DefinitionError("引数 \(key) の説明がありません") }
            try DefinitionLimits.check(value, "引数 \(key) の説明", atMost: DefinitionLimits.descriptionCharacters)
            parameters.append(Parameter(name: key, description: value))
        }
        let used = Set(command.flatMap(Delimited.placeholders))
        if let unknown = used.sorted().first(where: { name in !parameters.contains { $0.name == name } }) {
            throw DefinitionError("command の {\(unknown)} が parameters にありません")
        }
        if let unused = parameters.first(where: { !used.contains($0.name) }) {
            throw DefinitionError("引数 \(unused.name) が command に {\(unused.name)} として出てきません")
        }
        let timeout = try Self.timeout(matter)
        self.init(
            name: name, description: description, command: command, parameters: parameters,
            confirms: try CommandSyntax.confirms(matter), timeout: timeout, file: file)
    }

    private static func timeout(_ matter: FrontMatter) throws -> Int {
        guard let text = matter.fields["timeout"] else { return defaultTimeout }
        guard let seconds = Int(text), (1...longestTimeout).contains(seconds) else {
            throw DefinitionError("timeout は 1〜\(longestTimeout) の秒数です")
        }
        return seconds
    }
}
