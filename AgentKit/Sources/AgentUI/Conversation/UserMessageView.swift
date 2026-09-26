import SwiftUI

/// What the person wrote: a bubble on the right in the accent color with light on its top edge, as
/// Messages does. Color in the content layer is what the glass above lenses.
struct UserMessageView: View {
    let text: String

    var body: some View {
        HStack {
            Spacer(minLength: 60)
            Text(text)
                .font(MarkdownView.bodyFont)
                .lineSpacing(3)
                .foregroundStyle(.white)
                .textSelection(.enabled)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background {
                    let shape = RoundedRectangle(cornerRadius: 18)
                    ZStack {
                        shape.fill(.tint)
                        shape.fill(Theme.sheen)
                    }
                }
                .frame(maxWidth: TranscriptView.columnWidth * 0.8, alignment: .trailing)
        }
    }
}
