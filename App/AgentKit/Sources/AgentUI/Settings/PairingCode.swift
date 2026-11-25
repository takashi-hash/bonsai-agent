import SwiftUI

/// The six digits both Macs show, large and split in two halves so they are easy to compare aloud.
struct PairingCode: View {
    let code: String
    /// What the person is asked; nil once they answered.
    let question: String?
    /// An earlier pairing with the same Mac under another key.
    let replacing: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let question {
                Text(question)
            }
            Text("\(code.prefix(3)) \(code.suffix(3))")
                .font(.system(size: 34, weight: .semibold, design: .monospaced))
                .textSelection(.enabled)
            if let replacing {
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    Text("前にペアリングした「\(replacing)」とは鍵が違います。本人の Mac か確かめてから答えてください。")
                }
            }
        }
    }
}
