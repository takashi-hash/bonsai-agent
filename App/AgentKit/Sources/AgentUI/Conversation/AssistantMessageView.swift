import SwiftUI

/// An answer: the assistant's mark, then the text laid out as Markdown across the column, with
/// how long it took once it is finished.
struct AssistantMessageView: View {
    let text: String
    let detail: String?
    let isStreaming: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            AssistantAvatar().padding(.top, 1)
            VStack(alignment: .leading, spacing: 6) {
                MarkdownView(text: text, isStreaming: isStreaming)
                if let detail {
                    Text(detail).font(.caption).foregroundStyle(.tertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
