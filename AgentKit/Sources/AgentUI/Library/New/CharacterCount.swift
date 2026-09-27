import SwiftUI

/// "123 / 400" beside a field with a limit (the file is refused over it; DefinitionLimits), red
/// once over it.
struct CharacterCount: View {
    let text: String
    let limit: Int

    var body: some View {
        Text("\(text.count) / \(limit)")
            .font(.caption)
            .monospacedDigit()
            .foregroundStyle(text.count > limit ? Color.red : Color.secondary)
    }
}
