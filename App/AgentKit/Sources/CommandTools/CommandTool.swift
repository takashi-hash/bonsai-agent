import AgentFiles
import Foundation
import ToolKit

/// A tool from a definition file (`Tools/<name>.md`): its command, run with the values the model
/// fills in, in the main working folder. Only a child that names it in its `tools` has it; the
/// parent never does. Unless the file says `confirm: no`, the person is asked before a run (once
/// per answer when they refuse): what a command does cannot be taken back, unlike the file tools'
/// changes. In peer mode (ToolCallContext.peerMode) every run is asked about, whatever the file says.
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

    public init(definition: ToolDefinition, folders: any WorkingFolders, approver: any Approver, home: URL) {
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
        // The program is the file's first word as written, never a value the model filled in.
        guard let (program, arguments) = ProgramPath.resolve(CommandTemplate.fill(definition.command, with: values), home: home),
            definition.command.first?.contains("{") == false
        else {
            throw CommandToolError.programNotFound(definition.command.first ?? "")
        }
        if definition.confirms || ToolCallContext.peerMode {
            let request = ApprovalRequest(
                action: "コマンドを実行", target: CommandSyntax.line([program.path] + arguments),
                detail: "ツール \(name)（\(description)）。元に戻せません", reversibility: .irreversible)
            guard await approver.requestApprovalOnce(request, key: "refused-command:\(name)") else { throw CommandToolError.refused }
        }
        let folder = await folders.current().first ?? home
        let result = try await CommandRunner.run(program: program, arguments: arguments, currentDirectory: folder, timeout: definition.timeout)
        guard result.status == 0 else {
            let errors = Self.shown(result.stderr)
            let output = errors.isEmpty ? Self.shown(result.stdout) : errors
            throw CommandToolError.failed(status: result.status, output: String(output.suffix(Self.errorLimit)))
        }
        let output = Self.shown(result.stdout)
        if output.isEmpty { return "（出力なし）" }
        if output.count > Self.outputLimit { return String(output.prefix(Self.outputLimit)) + "…（長いので先頭だけ）" }
        return output
    }

    /// What the model reads of the command's output: trimmed, with its brackets escaped
    /// (NoteBrackets; the output may carry a page's text).
    private static func shown(_ text: String) -> String {
        NoteBrackets.escaped(text.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}
