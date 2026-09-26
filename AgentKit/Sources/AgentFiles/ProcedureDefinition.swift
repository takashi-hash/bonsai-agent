import Foundation

/// A fixed procedure as its file (`Procedures/<name>.md`) describes it: inputs with their default
/// values, and numbered steps of a few fixed kinds (ProcedureStep), which the app carries out one
/// by one. The model never reads the file; it is asked only for the bounded pieces.
///
///     ---
///     name: monthly-report
///     description: reports の各ファイルを要約して報告書を作る
///     inputs:
///       folder: reports
///       output: 月次報告-{年月}.docx
///     ---
///     1. 集める: {folder}/*.md
///     2. 各ファイルに頼む: 売上・費用・課題を 3 行で
///     3. まとめる: 月次報告の形に。数字はそのまま
///     4. 書き出す: {output}
///     5. 検査する: 見出し「売上」「課題」がある
public struct ProcedureDefinition: Sendable, Equatable {
    public let name: String
    /// One line in the list: what the procedure makes.
    public let description: String
    /// In file order; "{key}" in a step stands for the value ("{年月}" for the current month).
    public let inputs: [ProcedureInput]
    /// In file order. Each kind works on what an earlier step made, so the file is refused when
    /// that step is missing: 各ファイルに頼む and まとめる need a 集める before them, 書き出す one of
    /// those two, 検査する a 書き出す.
    public let steps: [ProcedureStep]
    public let file: URL

    public init(name: String, description: String, inputs: [ProcedureInput], steps: [ProcedureStep], file: URL) {
        self.name = name
        self.description = description
        self.inputs = inputs
        self.steps = steps
        self.file = file
    }

    /// Reads a file's text; throws a `DefinitionError` saying what to fix.
    init(reading text: String, file: URL) throws {
        let matter = try FrontMatter(text)
        try matter.checkKeys(allowed: ["name", "description", "inputs"], maps: ["inputs"])
        let name = try matter.name()
        let description = try matter.description()
        let inputs = matter.map("inputs").map { ProcedureInput(key: $0.key, defaultValue: $0.value) }
        let steps = try matter.body.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }.map(Self.step)
        guard !steps.isEmpty else {
            throw DefinitionError("段がありません（下の --- より後に「1. 集める: {folder}/*.md」のように書きます）")
        }
        try Self.checkOrder(steps)
        // A default naming another input ("報告-{folder}.md") would be ambiguous, so only the dates.
        for input in inputs {
            if let other = Self.placeholders(in: input.defaultValue).first(where: { !Self.runtimePlaceholders.contains($0) }) {
                throw DefinitionError("入力の既定値に使えるのは {年月} と {日付} だけです（\(input.key) に {\(other)} があります）")
            }
        }
        let known = Set(inputs.map(\.key)).union(Self.runtimePlaceholders)
        for step in steps {
            if let unknown = Self.placeholders(in: step.detail).first(where: { !known.contains($0) }) {
                throw DefinitionError("「{\(unknown)}」という入力はありません（inputs に書くか、{年月}・{日付} を使います）")
            }
        }
        self.init(name: name, description: description, inputs: inputs, steps: steps, file: file)
    }

    /// Placeholders the runner fills in without an input: the current month and day.
    private static let runtimePlaceholders = ["年月", "日付"]
    /// The kinds as the file names them, in the order the error message lists them.
    private static let titles = ["集める", "各ファイルに頼む", "まとめる", "書き出す", "検査する"]

    /// One non-empty line of the body: `N. 種類: 引数`, the number and dot optional.
    private static func step(_ line: String) throws -> ProcedureStep {
        var rest = Substring(line)
        if let dot = rest.firstIndex(of: "."), !rest[..<dot].isEmpty, rest[..<dot].allSatisfy(\.isNumber) {
            rest = rest[rest.index(after: dot)...]
        }
        guard let colon = rest.firstIndex(of: ":") else {
            throw DefinitionError("「\(line)」は「種類: 内容」の形にしてください（: は半角。例: 集める: {folder}/*.md）")
        }
        let kind = rest[..<colon].trimmingCharacters(in: .whitespaces)
        let argument = rest[rest.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        guard titles.contains(kind) else {
            throw DefinitionError("知らない段の種類「\(kind)」（使えるのは \(titles.joined(separator: "・"))）")
        }
        if kind == "検査する" {
            let items = quoted(in: argument)
            guard !items.isEmpty else {
                throw DefinitionError("検査する: 「」で囲んだ文字がありません（例: 検査する: 見出し「売上」「課題」がある）")
            }
            return .check(contains: items)
        }
        guard !argument.isEmpty else { throw DefinitionError("「\(kind):」の後に内容がありません") }
        switch kind {
        case "集める": return .collect(pattern: argument)
        case "各ファイルに頼む": return .askEachFile(request: argument)
        case "まとめる": return .combine(request: argument)
        default: return .write(path: argument)
        }
    }

    /// Each step works on what an earlier one made (the files of a 集める, the text of a
    /// 各ファイルに頼む or まとめる, the file of a 書き出す); throws naming the step to put before it.
    private static func checkOrder(_ steps: [ProcedureStep]) throws {
        var before: Set<String> = []
        for step in steps {
            let needed: [String] =
                switch step {
                case .collect: []
                case .askEachFile, .combine: ["集める"]
                case .write: ["各ファイルに頼む", "まとめる"]
                case .check: ["書き出す"]
                }
            guard needed.isEmpty || needed.contains(where: { before.contains($0) }) else {
                throw DefinitionError("「\(step.title)」の前に「\(needed.joined(separator: "」か「"))」を置いてください")
            }
            before.insert(step.title)
        }
    }

    /// The texts between 「 and 」, in order; the words outside are ignored (見出し「売上」がある).
    private static func quoted(in text: String) -> [String] {
        var items: [String] = []
        var rest = Substring(text)
        while let open = rest.firstIndex(of: "「"), let close = rest[open...].firstIndex(of: "」") {
            let item = String(rest[rest.index(after: open)..<close])
            if !item.isEmpty { items.append(item) }
            rest = rest[rest.index(after: close)...]
        }
        return items
    }

    /// The names between { and }, in order.
    private static func placeholders(in text: String) -> [String] {
        var names: [String] = []
        var rest = Substring(text)
        while let open = rest.firstIndex(of: "{"), let close = rest[open...].firstIndex(of: "}") {
            names.append(String(rest[rest.index(after: open)..<close]))
            rest = rest[rest.index(after: close)...]
        }
        return names
    }
}
