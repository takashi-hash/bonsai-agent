import AgentFiles
import Foundation
import MCPTools
import Testing
import ToolKit

@testable import Agents

/// What a conversation start reads: the app's definitions with the person's, ready to make a team.
@MainActor
struct TeamSourceTests {
    @Test func readsTheAppsDefinitionsWithThePersonsAndMakesTheTeam() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "definitions-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appending(path: "Agents"), withIntermediateDirectories: true)
        try "---\nname: notes\ndescription: メモを読むとき\ntools: read_file\n---\n指示\n"
            .write(to: folder.appending(path: "Agents/notes.md"), atomically: true, encoding: .utf8)

        let source = await TeamSource.read(personsFolder: folder, servers: MCPServerRegistry(), approver: RecordingApprover(approves: false))

        #expect(source.definitions.agents.map(\.name) == ["notes", "web"])
        #expect(source.serverTools.isEmpty)
        #expect(source.serverProblems.isEmpty)
        #expect(source.teamForInspection(listing: nil).children.map(\.name) == ["notes", "web"])
    }
}
