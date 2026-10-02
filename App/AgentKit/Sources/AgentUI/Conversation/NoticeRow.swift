import SwiftUI

/// A line from the app itself, lined up with the answer text: quiet for a note, red for an error.
struct NoticeRow: View {
    let text: String
    let isError: Bool

    var body: some View {
        Label(text, systemImage: isError ? "exclamationmark.triangle.fill" : "info.circle")
            .font(.callout)
            .foregroundStyle(isError ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
            .textSelection(.enabled)
            .padding(.leading, 36)
    }
}
