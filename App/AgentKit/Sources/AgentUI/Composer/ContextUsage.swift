import SwiftUI

/// Above the composer, on the right: how much the model holds of the conversation, against the
/// point where it is summed up and started over; while that happens, a note with a spinner.
struct ContextUsage: View {
    let tokens: Int?
    let limit: Int
    let isCompacting: Bool

    var body: some View {
        Group {
            if isCompacting {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text("会話を要約して整理しています…")
                }
            } else if let tokens {
                Text("\(tokens.formatted()) / \(limit.formatted())")
                    .monospacedDigit()
                    .help("モデルが持っている会話の長さ（トークン）。右の数に達すると要約し、続きはそこから始めます")
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}
