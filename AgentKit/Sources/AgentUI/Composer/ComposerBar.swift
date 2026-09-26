import SwiftUI

/// The bar that floats over the bottom of the conversation: the cards of what tools are waiting
/// for the person to allow, and the composer, in one glass container so the pieces blend
/// together; above them, small, the working folder new files go to.
struct ComposerBar: View {
    @Bindable var model: ChatModel
    let approvals: ApprovalCenter
    let folders: WorkingFolderList
    let suggestions: [AgentDirectory.Suggestion]
    var focus: FocusState<Bool>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            WorkingFolderButton(folders: folders, isCompact: true).padding(.leading, 12)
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
                ForEach(approvals.pending) { item in
                    ApprovalCard(request: item.request) { approvals.resolve(item.id, approved: $0) }
                }
                Composer(
                    text: $model.input, suggestions: suggestions, isEnabled: model.status == .ready,
                    canSend: model.canSend, isAnswering: model.isAnswering, focus: focus,
                    onSend: { model.send() },
                    onStop: {
                        approvals.denyAll()
                        model.stop()
                    })
            }
        }
    }
}
