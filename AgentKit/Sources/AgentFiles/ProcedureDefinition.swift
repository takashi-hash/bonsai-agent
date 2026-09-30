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
///     4. 子に頼む: @web 数字に関わる制度の変更があれば調べて足す
///     5. 書き出す: {output}
///     6. 検査する: 見出し「売上」「課題」がある
///     7. 確かめる: 売上と費用の数字が入力の文書と同じ
public struct ProcedureDefinition: DefinitionFile, Equatable {
    public static let kind = DefinitionKind.procedure
    public let name: String
    /// One line in the list: what the procedure makes.
    public let description: String
    /// In file order; "{key}" in a step stands for the value ("{年月}" for the current month).
    public let inputs: [ProcedureInput]
    /// In file order. Each kind works on what an earlier step made, so the file is refused when
    /// that step is missing: 各ファイルに頼む needs a 集める before it, まとめる a 集める or 子に頼む,
    /// 書き出す and 確かめる a step that made a text (各ファイルに頼む, まとめる, 子に頼む), 検査する a
    /// 書き出す. 集める and 子に頼む can come first.
    public let steps: [ProcedureStep]
    public let file: URL

    public init(name: String, description: String, inputs: [ProcedureInput], steps: [ProcedureStep], file: URL) {
        self.name = name
        self.description = description
        self.inputs = inputs
        self.steps = steps
        self.file = file
    }

    /// The children its 子に頼む steps name, each once, in step order.
    public var askedAgents: [String] {
        var names: [String] = []
        for case .askAgent(let name, _) in steps where !names.contains(name) {
            names.append(name)
        }
        return names
    }

    /// The definition as its file is written (what `init(reading:file:)` reads): the inputs as the
    /// indented map, the steps numbered.
    public var fileText: String {
        var lines = ["---", "name: \(name)", "description: \(description)"]
        if !inputs.isEmpty {
            lines.append("inputs:")
            lines += inputs.map { "  \($0.key): \($0.defaultValue)" }
        }
        lines.append("---")
        lines += steps.enumerated().map { "\($0.offset + 1). \($0.element.title): \($0.element.detail)" }
        lines.append("")
        return lines.joined(separator: "\n")
    }

    /// Reads a file's text; throws a `DefinitionError` saying what to fix.
    public init(reading text: String, file: URL) throws {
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
            if let other = Delimited.placeholders(in: input.defaultValue).first(where: { !Self.runtimePlaceholders.contains($0) }) {
                throw DefinitionError("入力の既定値に使えるのは {年月} と {日付} だけです（\(input.key) に {\(other)} があります）")
            }
        }
        let known = Set(inputs.map(\.key)).union(Self.runtimePlaceholders)
        for step in steps {
            if let unknown = Delimited.placeholders(in: step.detail).first(where: { !known.contains($0) }) {
                throw DefinitionError("「{\(unknown)}」という入力はありません（inputs に書くか、{年月}・{日付} を使います）")
            }
        }
        self.init(name: name, description: description, inputs: inputs, steps: steps, file: file)
    }

    /// Placeholders the runner fills in without an input: the current month ("2026-09") and day
    /// ("2026-09-26").
    public static let monthPlaceholder = "年月"
    public static let dayPlaceholder = "日付"
    private static let runtimePlaceholders = [monthPlaceholder, dayPlaceholder]

    /// One non-empty line of the body: `N. 種類: 引数`, the number and dot optional.
    private static func step(_ line: String) throws -> ProcedureStep {
        var rest = Substring(line)
        if let dot = rest.firstIndex(of: "."), !rest[..<dot].isEmpty, rest[..<dot].allSatisfy(\.isNumber) {
            rest = rest[rest.index(after: dot)...]
        }
        guard let colon = rest.firstIndex(of: ":") else {
            throw DefinitionError("「\(line)」は「種類: 内容」の形にしてください（: は半角。例: 集める: {folder}/*.md）")
        }
        let title = rest[..<colon].trimmingCharacters(in: .whitespaces)
        let argument = rest[rest.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        guard let kind = ProcedureStep.Kind(rawValue: title) else {
            throw DefinitionError("知らない段の種類「\(title)」（使えるのは \(ProcedureStep.Kind.allCases.map(\.rawValue).joined(separator: "・"))）")
        }
        // 検査する says what is wrong with its own words, an empty line included.
        guard kind == .check || !argument.isEmpty else { throw DefinitionError("「\(title):」の後に内容がありません") }
        switch kind {
        case .collect: return .collect(pattern: argument)
        case .askEachFile: return .askEachFile(request: argument)
        case .combine: return .combine(request: argument)
        case .askAgent: return try askAgent(argument)
        case .write: return .write(path: argument)
        case .check:
            let items = Delimited.items(in: argument, from: "「", to: "」").filter { !$0.isEmpty }
            guard !items.isEmpty else {
                throw DefinitionError("検査する: 「」で囲んだ文字がありません（例: 検査する: 見出し「売上」「課題」がある）")
            }
            return .check(contains: items)
        case .verify: return .verify(requirement: argument)
        }
    }

    /// "@web 頼む文": the child's name (as after @ in the chat), then what to ask it.
    private static func askAgent(_ argument: String) throws -> ProcedureStep {
        let form = DefinitionError("子に頼む: 「@名前 頼む文」の形にしてください（例: 子に頼む: @web 各項目の最新の情報を調べる）")
        guard argument.hasPrefix("@"), let space = argument.firstIndex(where: \.isWhitespace) else { throw form }
        let name = String(argument[argument.index(after: argument.startIndex)..<space])
        let request = argument[space...].trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, !request.isEmpty else { throw form }
        try DefinitionLimits.checkName(name)
        return .askAgent(name: name, request: request)
    }

    /// Each step works on what an earlier one made (the files of a 集める, the text of a
    /// 各ファイルに頼む, まとめる or 子に頼む, the file of a 書き出す); throws naming the step to put
    /// before it.
    private static func checkOrder(_ steps: [ProcedureStep]) throws {
        var before: Set<ProcedureStep.Kind> = []
        for step in steps {
            let needed: [ProcedureStep.Kind] =
                switch step.kind {
                case .collect, .askAgent: []
                case .askEachFile: [.collect]
                case .combine: [.collect, .askAgent]
                case .write, .verify: [.askEachFile, .combine, .askAgent]
                case .check: [.write]
                }
            guard needed.isEmpty || needed.contains(where: before.contains) else {
                throw DefinitionError("「\(step.title)」の前に「\(needed.map(\.rawValue).joined(separator: "」か「"))」を置いてください")
            }
            before.insert(step.kind)
        }
    }
}
