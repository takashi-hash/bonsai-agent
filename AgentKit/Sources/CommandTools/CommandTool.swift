import AgentFiles
import Foundation
import ToolKit

/// A tool from a definition file (`Tools/<name>.md`): its command, run with the values the model
/// fills in, in the main working folder. Only a child that names it in its `tools` has it; the
/// parent never does. Unless the file says `confirm: no`, the person is asked before every run:
/// what a command does cannot be taken back, unlike the file tools' changes.
public struct CommandTool: AgentTool {
    /// Characters of output the model gets; more would take it a minute to read.
    static let outputLimit = 4_000
    /// Characters from the end of a failed command's error text.
    static let errorLimit = 1_000

    let definition: ToolDefinition
    /// The working folders and the person's cards, shared with the file tools (FileAccess).
    let folders: any WorkingFolders
    let approver: any Approver
    let home: URL

    public init(definition: ToolDefinition, folders: any WorkingFolders, approver: any Approver, home: URL = .homeDirectory) {
        self.definition = definition
        self.folders = folders
        self.approver = approver
        self.home = home
    }

    public var name: String { definition.name }
    public let symbol = "terminal"
    public var description: String { definition.description }
    /// Every parameter of the file, a required string.
    public var parameters: [ToolParameter] {
        definition.parameters.map { .required($0.name, .string, $0.description) }
    }

    public func call(_ arguments: ToolArguments) async throws -> String {
        var values: [String: String] = [:]
        for parameter in definition.parameters {
            let value = try arguments.string(parameter.name)
            values[parameter.name] = ProgramPath.expandingHome(value, home: home)
        }
        let command = CommandTemplate.fill(definition.command, with: values)
        let program = definition.command.first ?? ""
        guard let executable = ProgramPath.locate(program, home: home) else {
            throw CommandToolError.programNotFound(program)
        }
        if definition.confirms {
            let request = ApprovalRequest(
                action: "コマンドを実行", target: Self.line(command), detail: "ツール \(name)（\(description)）。元に戻せません")
            guard await approver.requestApproval(request) else {
                ToolCallContext.turn?.noteRefusal()
                throw CommandToolError.refused
            }
        }
        let folder = await folders.current().first ?? home
        let result = try await CommandRunner.run(
            program: executable, arguments: Array(command.dropFirst()), currentDirectory: folder, timeout: definition.timeout)
        guard result.status == 0 else {
            let errors = Self.trimmed(result.stderr)
            let output = errors.isEmpty ? Self.trimmed(result.stdout) : errors
            throw CommandToolError.failed(status: result.status, output: String(output.suffix(Self.errorLimit)))
        }
        let output = Self.trimmed(result.stdout)
        if output.isEmpty { return "（出力なし）" }
        if output.count > Self.outputLimit { return String(output.prefix(Self.outputLimit)) + "…（長いので先頭だけ）" }
        return output
    }

    /// The command as one line for the card; a value with spaces in quotes, so the words stay apart.
    static func line(_ command: [String]) -> String {
        command.map { $0.contains(where: \.isWhitespace) ? "\"\($0)\"" : $0 }.joined(separator: " ")
    }

    private static func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
