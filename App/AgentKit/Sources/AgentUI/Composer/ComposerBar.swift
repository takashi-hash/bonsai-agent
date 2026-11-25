import SwiftUI

/// The bar that floats over the bottom of the conversation: the cards of what this conversation's
/// tools are waiting for the person to allow, and the composer, in one glass container so the
/// pieces blend together; above them, small, the working folder new files go to. Sending is the
/// window's decision (`onSend`: a message for the model, or a procedure to run); stopping ends
/// whichever is in progress (the answer, the procedure or the handover) and declines this
/// conversation's cards.
struct ComposerBar: View {
    @Bindable var model: ChatModel
    let approvals: ApprovalCenter
    let folders: WorkingFolderList
    let suggestions: [Suggestion]
    /// A file is being dragged over the conversation: the composer shows it will take it, and its
    /// field is disabled meanwhile so the drop reaches the conversation's handler (see Composer).
    let isDropTarget: Bool
    var focus: FocusState<Bool>.Binding
    let onSend: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                WorkingFolderButton(folders: folders, isCompact: true)
                Spacer()
                if let limit = model.contextLimit {
                    ContextUsage(tokens: model.contextTokens, limit: limit, isCompacting: model.isCompacting)
                }
            }
            .padding(.horizontal, 12)
            glass
        }
        .frame(maxWidth: TranscriptView.columnWidth)
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .padding(.bottom, 14)
    }

    private var glass: some View {
        GlassEffectContainer(spacing: 12) {
            VStack(spacing: 12) {
                ForEach(approvals.pending(in: model.conversations.currentID)) { item in
                    ApprovalCard(request: item.request) { approvals.resolve(item.id, approved: $0) }
                }
                Composer(
                    text: $model.input, suggestions: suggestions, isEnabled: model.status == .ready && !isDropTarget,
                    canSend: model.canSend, isAnswering: model.canStop,
                    isDropTarget: isDropTarget, focus: focus,
                    onSend: onSend,
                    onStop: {
                        approvals.denyAll(in: model.conversations.currentID)
                        model.stop()
                    })
            }
        }
    }
}
