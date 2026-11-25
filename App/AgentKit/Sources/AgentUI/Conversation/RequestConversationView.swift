import SwiftUI

/// A request from another Mac, shown in place of the chat (ChatModel.shownRequest): its
/// transcript (the request, the run's tool rows, the answer, how it ended), and floating over it
/// what waits for the person: the cards the run asked for, the return card, or, while it runs, a
/// line to stop and refuse it. Read-only: there is no composer, the person answers on the cards.
struct RequestConversationView: View {
    let record: ConversationRecord
    let approvals: ApprovalCenter
    let requests: IncomingRequests

    private var isRunning: Bool { record.peer?.state == .running }

    var body: some View {
        TranscriptView(messages: record.transcript.messages, isAnswering: isRunning, canUndo: !isRunning) { requests.undo($0, in: record.id) }
            .safeAreaBar(edge: .bottom) { bar }
            .background { AmbientBackground() }
    }

    private var bar: some View {
        GlassEffectContainer(spacing: 12) {
            VStack(spacing: 12) {
                ForEach(approvals.pending(in: record.id)) { item in
                    ApprovalCard(request: item.request) { approvals.resolve(item.id, approved: $0) }
                }
                if let session = record.peer {
                    if let reply = session.reply {
                        ReturnCard(peerName: session.peerName, reply: reply) { send in
                            if send { requests.send(record.id) } else { requests.decline(record.id) }
                        }
                    } else if isRunning {
                        running(session.peerName)
                    }
                }
            }
        }
        .frame(maxWidth: TranscriptView.columnWidth)
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .padding(.bottom, 14)
    }

    private func running(_ peerName: String) -> some View {
        HStack(spacing: 12) {
            ProgressView().controlSize(.small).frame(width: 24)
            Text("\(peerName) からの依頼を実行しています").font(.callout)
            Spacer(minLength: 12)
            Button("止めて断る") { requests.decline(record.id) }.buttonStyle(.bordered)
        }
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
    }
}
