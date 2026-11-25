import AgentUI
import SwiftUI
import WebTools

/// The app's scenes: the chat window and the ライブラリ window (agents, skills and procedures, ⌘L).
/// The browser, the approvals and the working folders exist once (Composition), and a web page can
/// be shown by one view only, so a second chat window would show the same cards and stop the app
/// when a page opens. So the window group's "New Window" is replaced by the File menu's 新しい会話
/// (⌘N), which is disabled whenever the window cannot start over (an empty replacement took the
/// whole File menu away, 閉じる with it). The Xcode app target only wraps this.
public struct AgentAppScene: Scene {
    public init() {}

    public var body: some Scene {
        WindowGroup("Bonsai Agent") {
            ChatView(
                folders: Composition.workingFolders, approvals: Composition.approvals, undo: Composition.changes,
                page: Composition.browser.page, agents: Composition.agents, requests: Composition.requests,
                conversations: Composition.conversations, attachments: Composition.attachments,
                incomingRequests: Composition.requestServer.requests, compaction: Composition.compaction, procedures: Composition.procedures,
                asking: Composition.asking, outgoingRequests: Composition.requestClient.requests, modelSetup: Composition.modelSetup
            ) { record in
                try await Composition.startConversation(for: record)
            }
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                NewConversationCommand()
            }
            CommandGroup(after: .help) {
                UninstallHelpCommand()
            }
            CommandGroup(after: .windowList) {
                LibraryWindow.Command()
            }
        }
        Window("ライブラリ", id: LibraryWindow.id) {
            LibraryView(agents: Composition.agents, requests: Composition.requests)
        }
        Window("アプリのデータを消す", id: EraseDataView.windowID) {
            EraseDataView(eraser: Composition.eraser, conversations: Composition.conversations)
        }
        .windowResizability(.contentSize)
        Settings {
            SettingsView(modelSetup: Composition.modelSetup, peers: Composition.peers)
        }
        Window("アンインストールのしかた", id: UninstallHelpView.windowID) {
            UninstallHelpView(places: Composition.eraser.locations)
        }
        .windowResizability(.contentSize)
    }
}
