import AgentFiles
import CommandTools
import FileTools
import ToolKit

/// Makes the commands of the definition files (Tools/<name>.md) into tools on a workspace's
/// folders and cards. One whose program is not on this Mac is left out and its file reported,
/// like a definition that does not fit.
enum CommandToolLoader {
    static func tools(
        _ definitions: [ToolDefinition], workspace: FileWorkspace
    ) -> (tools: [any AgentTool], problems: [DefinitionProblem]) {
        var tools: [any AgentTool] = []
        var problems: [DefinitionProblem] = []
        for definition in definitions {
            let program = definition.command.first ?? ""
            if ProgramPath.resolve(definition.command, home: workspace.home) != nil {
                tools.append(CommandTool(definition: definition, folders: workspace.folders, approver: workspace.approver, home: workspace.home))
            } else {
                problems.append(
                    DefinitionProblem(
                        file: definition.file,
                        message: "command のプログラム「\(program)」が見つかりません（フルパスで書くか、PATH にある名前にしてください）"))
            }
        }
        return (tools, problems)
    }
}
