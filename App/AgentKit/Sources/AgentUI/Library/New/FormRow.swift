import SwiftUI

/// One field of a "new definition" form: its label, the control, and under the control what to
/// put there (a line per hint). A text with a limit shows its count at the end of the last line.
struct FormRow<Control: View>: View {
    let label: String
    let hints: [String]
    /// The text a limit applies to, with the limit.
    let count: (text: String, limit: Int)?
    let control: Control

    init(label: String, hint: String..., count: (text: String, limit: Int)? = nil, @ViewBuilder control: () -> Control) {
        self.label = label
        hints = hint
        self.count = count
        self.control = control()
    }

    var body: some View {
        InfoRow(label: label) {
            VStack(alignment: .leading, spacing: 3) {
                control
                ForEach(hints.dropLast(), id: \.self) { hint in
                    Text(hint).font(.caption).foregroundStyle(.secondary)
                }
                HStack {
                    Text(hints.last ?? "").font(.caption).foregroundStyle(.secondary)
                    if let count {
                        Spacer(minLength: 0)
                        CharacterCount(text: count.text, limit: count.limit)
                    }
                }
            }
        }
    }
}
