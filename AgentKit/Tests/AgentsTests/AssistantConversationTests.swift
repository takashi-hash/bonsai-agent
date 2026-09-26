import FileTools
import Foundation
import Testing
import ToolKit

@testable import Agents

/// The model learns the working folders from the messages, so it follows the person's changes.
struct AssistantConversationTests {
    @Test func tellsTheFoldersWithTheFirstMessageAndAfterEachChange() async throws {
        let home = URL(fileURLWithPath: "/Users/a")
        let folders = InMemoryWorkingFolders([home.appending(path: "Documents/BonsaiAgent")])
        let workspace = FileWorkspace(
            home: home, folders: folders, approver: RecordingApprover(approves: false),
            changes: FileChanges(backups: home, trash: .folder(home)))
        let model = RecordingConversation()
        let conversation = AssistantConversation(model, workspace: workspace)

        for try await _ in conversation.send("一つ目") {}
        for try await _ in conversation.send("二つ目") {}
        await folders.set([home.appending(path: "Documents/DNS 学習資料"), home.appending(path: "Desktop")])
        for try await _ in conversation.send("三つ目") {}

        #expect(
            await model.messages == [
                "［作業フォルダ: ~/Documents/BonsaiAgent（相対パスの起点）］\n一つ目",
                "二つ目",
                "［作業フォルダが変わりました: ~/Documents/DNS 学習資料（相対パスの起点）、~/Desktop］\n三つ目",
            ])
    }
}
