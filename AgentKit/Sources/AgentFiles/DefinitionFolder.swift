import Foundation

/// Reads one folder of definitions, a kind at a time at its place (DefinitionKind). A file with a
/// problem is left out and reported; the others still load. A missing folder has none.
enum DefinitionFolder {
    static func read(_ root: URL) -> Definitions {
        var problems: [DefinitionProblem] = []
        let agents: [AgentDefinition] = read(in: root, &problems)
        let skills: [SkillDefinition] = read(in: root, &problems)
        let procedures: [ProcedureDefinition] = read(in: root, &problems)
        let tools: [ToolDefinition] = read(in: root, &problems)
        let servers: [ServerDefinition] = read(in: root, &problems)
        return Definitions(agents: agents, skills: skills, procedures: procedures, tools: tools, servers: servers, problems: problems)
    }

    /// Where a definition file read from one folder sits in another: the same place in the layout.
    static func place(of file: URL, in root: URL) -> URL {
        guard let (kind, name) = DefinitionKind.kindAndName(of: file) else { return root.appending(path: file.lastPathComponent) }
        return kind.file(named: name, in: root)
    }

    /// The files of one kind: every name in the kind's folder (a skill's name is its folder), in
    /// name order, so which of two files with the same name wins does not depend on the disk.
    private static func read<Definition: DefinitionFile>(in root: URL, _ problems: inout [DefinitionProblem]) -> [Definition] {
        let kind = Definition.kind
        var definitions: [Definition] = []
        let items = try? FileManager.default.contentsOfDirectory(
            at: kind.folder(in: root), includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])
        for item in (items ?? []).sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            let isFolder = (try? item.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
            guard kind == .skill ? isFolder : item.pathExtension == "md" else { continue }
            let name = kind == .skill ? item.lastPathComponent : item.deletingPathExtension().lastPathComponent
            let file = kind.file(named: name, in: root)
            do {
                definitions.append(try Definition(reading: try text(of: file), file: file))
            } catch {
                problems.append(DefinitionProblem(file: file, message: "\(error)"))
            }
        }
        return definitions
    }

    private static func text(of file: URL) throws -> String {
        guard FileManager.default.fileExists(atPath: file.path) else {
            throw DefinitionError("ファイルがありません（スキルはフォルダの中の SKILL.md に書きます）")
        }
        guard let text = try? String(contentsOf: file, encoding: .utf8) else {
            throw DefinitionError("UTF-8 の文章として読めません")
        }
        return text
    }
}
