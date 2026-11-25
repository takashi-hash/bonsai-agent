public import AgentCore
public import SwiftUI
public import ToolKit
public import WebKit

/// The chat window: the sidebar with the conversations, the conversation with the composer
/// floating over it and a soft light behind it that runs on under the toolbar, and the agent's web
/// page beside it. The toolbar holds the working folders and opens the ライブラリ window. Only
/// arranges the parts; each part is its own view. The page is a fixed-width column, not
/// `.inspector` (the web view inside an AppKit-hosted inspector column changed its size during the
/// window's layout, which AppKit stops the app for) and not an `HSplitView` (it squeezed the page
/// below its minimum and pushed the sidebar off).
/// - folders: the working folders, shown and edited from the toolbar.
/// - approvals: where tools wait for the person (adding a folder, sending a web form); each
///   request of the conversation shown is a card over the composer, and each one approved without
///   asking (as the person chose) a notice in the conversation.
/// - undo: takes back what a tool call changed (the 元に戻す buttons).
/// - page: the agent's web page, shown beside the conversation once it has opened one.
/// - agents: the child agents, skills and procedures (for the composer's completions and "/name"
///   runs).
/// - requests: what the person chose in the ライブラリ window for this chat to take (an address
///   to type, a procedure to run).
/// - conversations: the conversations, shown in the sidebar.
/// - attachments: how files dropped on the conversation or pasted into the composer are named.
/// - incomingRequests: the requests from other Macs; one picked in the sidebar is shown read-only
///   with its cards and return card (RequestConversationView).
/// - compaction: when a conversation that grew long is summed up and started over; nil never does.
/// - procedures: carries out the procedures the person starts (the ライブラリ window's 実行, or
///   "/name" alone in the composer); nil when the app has none.
/// - asking: sends "@mac:<name> …" to that paired Mac, whose handles the composer completes; each
///   request is a card in the conversation; nil when the app has none.
/// - outgoingRequests: the requests sent to paired Macs (the person's and the agent's): canceled
///   from their cards, forgotten with their conversation, and told to the model; nil when the app
///   has none.
/// - start: creates the model's side of a conversation from its record; the model loads on first use.
public struct ChatView: View {
    @State private var model: ChatModel
    @State private var showsPage = false
    @State private var isDropTarget = false
    @FocusState private var composerFocused: Bool
    @Environment(\.openWindow) private var openWindow
    private let folders: WorkingFolderList
    private let approvals: ApprovalCenter
    private let page: WebPage
    private let agents: AgentDirectory
    private let requests: ChatRequests
    private let attachments: FileAttachments
    private let incomingRequests: IncomingRequests
    private let modelSetup: ModelSetup?

    public init(
        folders: WorkingFolderList, approvals: ApprovalCenter, undo: any ChangeUndoing, page: WebPage,
        agents: AgentDirectory, requests: ChatRequests, conversations: ConversationList, attachments: FileAttachments,
        incomingRequests: IncomingRequests, compaction: Compaction? = nil,
        procedures: (any ProcedureRunning)? = nil, asking: PeerAsking? = nil, outgoingRequests: OutgoingRequests? = nil,
        modelSetup: ModelSetup? = nil,
        start: @escaping @Sendable (ConversationRecord) async throws -> any AgentConversation
    ) {
        _model = State(
            initialValue: ChatModel(
                undoer: undo, conversations: conversations, compaction: compaction, procedures: procedures, asking: asking,
                outgoingRequests: outgoingRequests, approvals: approvals, start: start))
        self.folders = folders
        self.approvals = approvals
        self.page = page
        self.agents = agents
        self.requests = requests
        self.attachments = attachments
        self.incomingRequests = incomingRequests
        self.modelSetup = modelSetup
    }

    public var body: some View {
        NavigationSplitView {
            ConversationSidebar(model: model, approvals: approvals)
        } detail: {
            HStack(spacing: 0) {
                conversation.frame(minWidth: Self.conversationWidth, maxWidth: .infinity)
                if showsPage {
                    Divider()
                    WebPanel(page: page) { showsPage = false }.frame(width: Self.pageWidth)
                }
            }
            .navigationTitle(ChatWindow.title)
            .toolbar { toolbar }
        }
        .frame(minWidth: 960, minHeight: 600)
        .focusedSceneValue(\.newConversation, newConversation)
        .task { await model.begin() }
        // Told to the list both windows share, so the erase window knows the chat (or a request) is busy.
        .onChange(of: model.canStop || incomingRequests.isRunning, initial: true) { _, working in model.conversations.isWorking = working }
        .onChange(of: model.status) {
            if model.status == .ready { composerFocused = true }
        }
        .onChange(of: page.url) {
            guard page.url != nil else { return }
            showsPage = true
            WindowWidth.ensure(atLeast: Self.widthWithPage)
        }
        .onChange(of: requests.address) {
            guard let address = requests.takeAddress() else { return }
            model.showChat()
            model.insertAddress(address)
            composerFocused = true
            ChatWindow.activate()
        }
        .onChange(of: requests.procedure) {
            guard let request = requests.takeProcedure() else { return }
            model.showChat()
            model.runProcedure(request.definition, inputs: request.inputs)
            ChatWindow.activate()
        }
    }

    static let conversationWidth: CGFloat = 560
    static let pageWidth: CGFloat = 520
    /// The sidebar (260), the conversation and the page.
    static let widthWithPage: CGFloat = 260 + conversationWidth + pageWidth

    /// Drops the conversation and whatever its tools were waiting for, and starts a new one. The
    /// toolbar button and the File menu's 新しい会話 (⌘N) both do this. A request conversation shown
    /// meanwhile is never the current one, so its cards keep waiting.
    private func startOver() {
        approvals.denyAll(in: model.conversations.currentID)
        Task { await model.newConversation() }
    }

    /// What the File menu's 新しい会話 does in this window: nothing while it cannot start over.
    private var newConversation: NewConversationAction.Value? {
        model.canStartOver ? { startOver() } : nil
    }

    @ViewBuilder
    private var conversation: some View {
        if let id = model.shownRequest, let record = model.conversations.record(id) {
            RequestConversationView(record: record, approvals: approvals, requests: incomingRequests)
        } else {
            chat
        }
    }

    private var chat: some View {
        TranscriptView(
            messages: model.messages, isAnswering: model.isAnswering, reading: model.reading, isWaiting: model.isWaitingForModel,
            canUndo: model.canUndo, asked: Dictionary(uniqueKeysWithValues: model.conversations.current.asked.map { ($0.id, $0) }),
            onCancel: { model.cancelRequest($0) }
        ) { model.undo($0) }
            .safeAreaBar(edge: .bottom) {
                ComposerBar(
                    model: model, approvals: approvals, folders: folders,
                    suggestions: Suggestion.matching(
                        model.input, agents: agents.agents, skills: agents.skills, procedures: agents.procedures,
                        macs: model.asking?.handles ?? []),
                    isDropTarget: isDropTarget, focus: $composerFocused, onSend: { model.submit(procedures: agents.procedures) })
            }
            .modifier(
                FileAttachmentTarget(
                    attachments: attachments, model: model, composerFocused: $composerFocused, isDropTarget: $isDropTarget))
            .overlay {
                if model.status == .needsModel, let modelSetup {
                    // Over the conversation too: a conversation opened from the sidebar has messages.
                    ModelSetupView(setup: modelSetup) { Task { await model.begin() } }
                } else if model.messages.isEmpty {
                    ConversationPlaceholder(status: model.status, onRetry: { Task { await model.begin() } }) { suggestion in
                        model.input = suggestion
                        model.send()
                    }
                }
            }
            .background { AmbientBackground() }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            WorkingFolderButton(folders: folders)
        }
        ToolbarItem(placement: .primaryAction) {
            Button("ライブラリ", systemImage: "books.vertical") { openWindow(id: LibraryWindow.id) }
                .help("エージェント・スキル・定型処理の一覧と中身（⌘L）")
        }
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItem(placement: .primaryAction) {
            Button("新しい会話", systemImage: "square.and.pencil", action: startOver)
                .disabled(!model.canStartOver)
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
