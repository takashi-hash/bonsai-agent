import SwiftUI

/// Makes the conversation take files: dropped anywhere on it, or pasted into the composer after
/// being copied in the Finder (FilePasteWatcher). Their paths go into the composer's text
/// (FileAttachments), and the composer keeps or gets the focus with the caret after them. The
/// field is disabled while a drag hovers (`isDropTarget`; it would otherwise take the drop itself:
/// raw absolute path, selected), and focusing it by code selects all, hence ComposerCaret.
struct FileAttachmentTarget: ViewModifier {
    let attachments: FileAttachments
    @Bindable var model: ChatModel
    var composerFocused: FocusState<Bool>.Binding
    @Binding var isDropTarget: Bool
    /// The composer had the focus when a drag came in (or took the drop): it gets it back when the
    /// drag ends.
    @State private var focusAfterDrag = false
    @State private var pasteWatcher: FilePasteWatcher?

    func body(content: Content) -> some View {
        content
            .dropDestination(for: URL.self) { urls, _ in
                let files = urls.filter(\.isFileURL)
                guard !files.isEmpty else { return false }
                add(files)
                focusAfterDrag = true
                focusComposer()
                return true
            } isTargeted: { targeted in
                if targeted { focusAfterDrag = composerFocused.wrappedValue }
                isDropTarget = targeted
                if !targeted, focusAfterDrag { focusComposer() }
            }
            .onAppear {
                let watcher = FilePasteWatcher { add($0) }
                watcher.isComposerFocused = composerFocused.wrappedValue
                pasteWatcher = watcher
            }
            .onDisappear {
                pasteWatcher?.stop()
                pasteWatcher = nil
            }
            .onChange(of: composerFocused.wrappedValue) { pasteWatcher?.isComposerFocused = composerFocused.wrappedValue }
    }

    /// The paths go into the text; a request to another Mac takes the files along (PeerAsking).
    private func add(_ files: [URL]) {
        model.input = attachments.text(adding: files, to: model.input)
        model.asking?.attach(files, shownAs: files.map(attachments.name))
    }

    private func focusComposer() {
        composerFocused.wrappedValue = true
        ComposerCaret.moveToEnd()
    }
}
