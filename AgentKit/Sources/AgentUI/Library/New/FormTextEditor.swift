import SwiftUI

/// A text of many lines in a "new definition" form (an agent's instructions, a skill's steps):
/// an editor of a fixed height, with the hairline border the one-line fields have.
struct FormTextEditor: View {
    @Binding var text: String
    let height: CGFloat

    var body: some View {
        TextEditor(text: $text)
            .font(.callout)
            .frame(height: height)
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.hairline))
    }
}
