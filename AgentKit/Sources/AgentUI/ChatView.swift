import AgentCore
import FileTools
import SwiftUI
import ToolKit
import WebKit

/// The chat window: the sidebar with the conversations, the conversation with the composer
/// floating over it and a soft light behind it that runs on under the toolbar, and the agent's web
/// page beside it. The toolbar holds the working folders and opens the ライブラリ window. Only
/// arranges the parts; each part is its own view. The page is a fixed-width column, not
/// `.inspector` (the web view inside an AppKit-hosted inspector column changed its size during the
/// window's layout, which AppKit stops the app for) and not an `HSplitView` (it squeezed the page
/// below its minimum and pushed the sidebar off).
/// - folders: the working folders, shown and edited from the toolbar.
/// - approvals: where tools wait for the person (adding a folder, sending a web form); each
///   request is shown as a card over the composer.
/// - undo: takes back what a tool call changed (the 元に戻す buttons).
/// - page: the agent's web page, shown beside the conversation once it has opened one.
/// - agents: the child agents and skills (for the composer's completions and the ライブラリ window).
/// - conversations: the conversations, shown in the sidebar.
/// - compaction: when a conversation that grew long is summed up and started over; nil never does.
/// - start: creates the model's side of a conversation from its record; the model loads on first use.
public struct ChatView: View {
    @State private var model: ChatModel
    @State private var showsPage = false
    @State private var isDropTarget = false
    /// The composer had the focus when a drag came in (or takes the drop): it gets it back when the
    /// drag ends, with the caret after the text (the field is disabled during the drag).
    @State private var focusComposerAfterDrag = false
    @FocusState private var composerFocused: Bool
    @Environment(\.openWindow) private var openWindow
    private let folders: WorkingFolderList
    private let approvals: ApprovalCenter
    private let page: WebPage
    private let agents: AgentDirectory

    public init(
        folders: WorkingFolderList, approvals: ApprovalCenter, undo: any ChangeUndoing, page: WebPage,
        agents: AgentDirectory, conversations: ConversationList, compaction: Compaction? = nil,
        start: @escaping @Sendable (ConversationRecord) async throws -> any AgentConversation
    ) {
        _model = State(initialValue: ChatModel(undoer: undo, conversations: conversations, compaction: compaction, start: start))
        self.folders = folders
        self.approvals = approvals
        self.page = page
        self.agents = agents
    }

    public var body: some View {
        NavigationSplitView {
            ConversationSidebar(model: model)
        } detail: {
            HStack(spacing: 0) {
                conversation.frame(minWidth: Self.conversationWidth, maxWidth: .infinity)
                if showsPage {
                    Divider()
                    WebPanel(page: page) { showsPage = false }.frame(width: Self.pageWidth)
                }
            }
            .navigationTitle("Bonsai Agent")
            .toolbar { toolbar }
        }
        .frame(minWidth: 960, minHeight: 600)
        .focusedSceneValue(\.newConversation, newConversation)
        .task { await model.begin() }
        .onChange(of: model.status) {
            if model.status == .ready { composerFocused = true }
        }
        .onChange(of: page.url) {
            guard page.url != nil else { return }
            showsPage = true
            WindowWidth.ensure(atLeast: Self.widthWithPage)
        }
        .onChange(of: agents.pendingAddress) {
            guard let address = agents.takeAddress() else { return }
            model.insertAddress(address)
            composerFocused = true
            ChatWindow.activate()
        }
    }

    static let conversationWidth: CGFloat = 560
    static let pageWidth: CGFloat = 520
    /// The sidebar (260), the conversation and the page.
    static let widthWithPage: CGFloat = 260 + conversationWidth + pageWidth

    /// Not while an answer is being written (the model may still be using the files) and not
    /// before the model is ready.
    private var canStartOver: Bool {
        !model.isAnswering && model.status == .ready
    }

    /// Drops the conversation and whatever the tools were waiting for, and starts a new one. The
    /// toolbar button and the File menu's 新しい会話 (⌘N) both do this.
    private func startOver() {
        approvals.denyAll()
        Task { await model.newConversation() }
    }

    /// What the File menu's 新しい会話 does in this window: nothing while it cannot start over.
    private var newConversation: NewConversationAction.Value? {
        canStartOver ? { startOver() } : nil
    }

    private var conversation: some View {
        TranscriptView(messages: model.messages, isAnswering: model.isAnswering, canUndo: model.canUndo) { model.undo($0) }
            .safeAreaBar(edge: .bottom) {
                ComposerBar(
                    model: model, approvals: approvals, folders: folders, suggestions: agents.suggestions(for: model.input),
                    isDropTarget: isDropTarget, focus: $composerFocused)
            }
            .dropDestination(for: URL.self) { urls, _ in
                dropped(urls.filter(\.isFileURL))
            } isTargeted: { targeted in
                if targeted { focusComposerAfterDrag = composerFocused }
                isDropTarget = targeted
                if !targeted, focusComposerAfterDrag { focusComposer() }
            }
            .overlay {
                if model.messages.isEmpty {
                    ConversationPlaceholder(status: model.status, onRetry: { Task { await model.begin() } }) { suggestion in
                        model.input = suggestion
                        model.send()
                    }
                }
            }
            .background { AmbientBackground() }
    }

    /// Files and folders dropped anywhere on the conversation go into the composer as the paths
    /// the model reads (the tools' own rule: relative inside the main working folder, ~/… in the
    /// home folder), so the person can ask about them or just send.
    private func dropped(_ files: [URL]) -> Bool {
        guard !files.isEmpty else { return false }
        let names = PathNames(home: .homeDirectory, main: folders.folders[0])
        model.insertPaths(files.map(names.shown))
        focusComposerAfterDrag = true
        focusComposer()
        return true
    }

    /// Focus by code selects the whole text; the caret goes after it instead.
    private func focusComposer() {
        composerFocused = true
        ComposerCaret.moveToEnd()
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            WorkingFolderButton(folders: folders)
        }
        ToolbarItem(placement: .primaryAction) {
            Button("ライブラリ", systemImage: "books.vertical") { openWindow(id: LibraryWindow.id) }
                .help("エージェントとスキルの一覧と中身（⌘L）")
        }
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItem(placement: .primaryAction) {
            Button("新しい会話", systemImage: "square.and.pencil", action: startOver)
                .disabled(!canStartOver)
                .help("新しい会話（⌘N）")
        }
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItem(placement: .primaryAction) {
            Toggle("ウェブページ", systemImage: "globe", isOn: $showsPage)
                .keyboardShortcut("i", modifiers: [.command, .option])
                .disabled(page.url == nil)
                .help("エージェントが開いたページを表示（⌥⌘I）")
        }
    }
}
