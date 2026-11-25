import SwiftUI

/// The conversation: the messages in a centered column, kept scrolled to the newest one while the
/// person is near the end (scrolling up to read stops the following until they come back). The
/// content runs under the toolbar and the composer with the system's scroll edge effect.
struct TranscriptView: View {
    let messages: [ChatTranscript.Message]
    let isAnswering: Bool
    /// How far a long read has come, shown with the typing dots.
    var reading: ReadingProgress?
    /// The answer waits for other work on the model: 順番待ち with the typing dots.
    var isWaiting = false
    let canUndo: Bool
    /// The requests the conversation sent other Macs, by session id, for their cards.
    var asked: [UUID: AskingSession] = [:]
    var onCancel: (UUID) -> Void = { _ in }
    let onUndo: (UUID) -> Void

    @State private var follows = true
    private static let end = "end"

    /// About 70 characters per line: what reads well, in chat apps and elsewhere.
    static let columnWidth: CGFloat = 760
    /// How far above the end the person can be and still be following (the composer and a card
    /// cover about this much of the content).
    static let followDistance: CGFloat = 200

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    ForEach(messages) { message in
                        MessageRow(
                            message: message, isStreaming: isAnswering && message.id == messages.last?.id,
                            canUndo: canUndo, onUndo: { onUndo(message.id) }, asked: asked[message.id]
                        ) { onCancel(message.id) }
                    }
                    if isAnswering, messages.last?.kind != .assistant {
                        TypingIndicator(reading: reading, isWaiting: isWaiting)
                    }
                    Color.clear.frame(height: 1).id(Self.end)
                }
                .frame(maxWidth: Self.columnWidth)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 24)
                .padding(.top, 16)
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentSize.height - geometry.visibleRect.maxY <= Self.followDistance
            } action: { _, nearEnd in
                follows = nearEnd
            }
            // The visible part changes when a card appears over the composer: keep the end in view.
            .onScrollGeometryChange(for: CGFloat.self, of: \.containerSize.height) { _, _ in
                if follows { proxy.scrollTo(Self.end, anchor: .bottom) }
            }
            .onChange(of: messages) {
                if follows { proxy.scrollTo(Self.end, anchor: .bottom) }
            }
        }
    }
}
