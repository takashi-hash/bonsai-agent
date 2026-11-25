import SwiftUI

/// Where the person types: a glass field that grows with the text, and one round button that
/// sends, or stops the answer being written. The button sits at the end of the last line, centered
/// on it, however many lines there are. Return sends; Option-Return starts a new line. Typing "@"
/// offers the child agents to address directly and the paired Macs to ask, "/" the skills whose
/// steps to send along. While a file is dragged over the conversation the glass takes the accent
/// color and the field is disabled: dropped on the field, the file would otherwise be taken by the
/// text field's own drop handling (its raw absolute path, selected) instead of the conversation's
/// (ChatView), which writes the path the way the model reads it. (Merely refusing hits left the
/// drop with no taker.)
struct Composer: View {
    @Binding var text: String
    let suggestions: [Suggestion]
    let isEnabled: Bool
    let canSend: Bool
    let isAnswering: Bool
    let isDropTarget: Bool
    var focus: FocusState<Bool>.Binding
    let onSend: () -> Void
    let onStop: () -> Void

    /// One line of text with its padding; the button is centered in it.
    private static let lineHeight: CGFloat = 44
    private static let buttonSize: CGFloat = 30

    var body: some View {
        TextField("メッセージを入力（@名前 で直接頼む、/名前 で手順を指定）", text: $text, axis: .vertical)
            .textFieldStyle(.plain)
            .font(MarkdownView.bodyFont)
            .lineLimit(1...8)
            .focused(focus)
            .textInputSuggestions(suggestions) { suggestion in
                Text("\(suggestion.text)  \(suggestion.description)").textInputCompletion(suggestion.text + " ")
            }
            .onSubmit(onSend)
            .disabled(!isEnabled)
            .padding(.leading, 18)
            .padding(.trailing, Self.lineHeight + 4)
            .padding(.vertical, 12)
            .frame(minHeight: Self.lineHeight)
            .overlay(alignment: .bottomTrailing) {
                button
                    .frame(width: Self.buttonSize, height: Self.buttonSize)
                    .padding((Self.lineHeight - Self.buttonSize) / 2)
            }
            .glassEffect(.regular.tint(isDropTarget ? Color.accentColor.opacity(0.3) : nil), in: .rect(cornerRadius: Self.lineHeight / 2))
            .animation(.easeOut(duration: 0.15), value: isDropTarget)
    }

    @ViewBuilder
    private var button: some View {
        Group {
            if isAnswering {
                Button("停止", systemImage: "stop.fill", action: onStop)
                    .keyboardShortcut(".", modifiers: .command)
                    .help("回答や定型処理を止める（⌘.）")
            } else {
                Button("送信", systemImage: "arrow.up", action: onSend)
                    .disabled(!canSend)
                    .help("送信（Return）。改行は Option+Return")
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.circle)
        .controlSize(.large)
    }
}
