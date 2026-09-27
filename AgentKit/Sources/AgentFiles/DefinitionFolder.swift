import Foundation

/// Reads one folder of definitions:
///
///     Agents/<name>.md
///     Skills/<name>/SKILL.md
///     Procedures/<name>.md
///     Tools/<name>.md
///     MCP/<name>.md
///
/// A file with a problem is left out and reported; the others still load. A missing folder has none.
enum DefinitionFolder {
    static let agentsFolder = "Agents"
    static let skillsFolder = "Skills"
    static let skillFile = "SKILL.md"
    static let proceduresFolder = "Procedures"
    static let toolsFolder = "Tools"
    static let serversFolder = "MCP"

    static func read(_ root: URL) -> Definitions {
        var found = Definitions()
        for file in contents(of: root.appending(path: agentsFolder)) where file.pathExtension == "md" {
            do {
                found.agents.append(try AgentDefinition(reading: try text(of: file), file: file))
            } catch {
                found.problems.append(problem(file, error))
            }
        }
        for folder in contents(of: root.appending(path: skillsFolder)) where isFolder(folder) {
            let file = folder.appending(path: skillFile)
            do {
                found.skills.append(try SkillDefinition(reading: try text(of: file), file: file))
            } catch {
                found.problems.append(problem(file, error))
            }
        }
        for file in contents(of: root.appending(path: proceduresFolder)) where file.pathExtension == "md" {
            do {
                found.procedures.append(try ProcedureDefinition(reading: try text(of: file), file: file))
            } catch {
                found.problems.append(problem(file, error))
            }
        }
        for file in contents(of: root.appending(path: toolsFolder)) where file.pathExtension == "md" {
            do {
                found.tools.append(try ToolDefinition(reading: try text(of: file), file: file))
            } catch {
                found.problems.append(problem(file, error))
            }
        }
        for file in contents(of: root.appending(path: serversFolder)) where file.pathExtension == "md" {
            do {
                found.servers.append(try ServerDefinition(reading: try text(of: file), file: file))
            } catch {
                found.problems.append(problem(file, error))
            }
        }
        return found
    }

    /// Where a definition file read from one folder sits in another: the same last parts of the path
    /// (`Agents/web.md`, `Skills/weather/SKILL.md`, `Procedures/monthly-report.md`, `Tools/word-count.md`,
    /// `MCP/glossary.md`). Only a skill's file has a folder of its own, told by its fixed name.
    static func place(of file: URL, in root: URL) -> URL {
        let depth = file.lastPathComponent == skillFile ? 3 : 2
        return root.appending(path: file.pathComponents.suffix(depth).joined(separator: "/"))
    }

    /// Sorted, so which of two files with the same name wins does not depend on the disk.
    private static func contents(of folder: URL) -> [URL] {
        let items = try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])
        return (items ?? []).sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    private static func isFolder(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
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

    private static func problem(_ file: URL, _ error: any Error) -> DefinitionProblem {
        DefinitionProblem(file: file, message: (error as? DefinitionError)?.message ?? "\(error)")
    }
}
