import SwiftUI
import ToolKit

/// Asks the person to allow or cancel one operation: what, on what, and why, with the two
/// answers beside it. Only its symbol is colored, so it asks without shouting.
struct ApprovalCard: View {
    let request: ApprovalRequest
    let answer: (Bool) -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "hand.raised.fill").font(.title3).foregroundStyle(.orange).frame(width: 24)
            VStack(alignment: .leading, spacing: 3) {
                Text(request.action).font(.headline)
                Text(request.target).font(.callout.monospaced()).textSelection(.enabled)
                if let detail = request.detail {
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 12)
            Button("やめる") { answer(false) }
            Button("許可する") { answer(true) }.buttonStyle(.borderedProminent)
        }
        .buttonStyle(.bordered)
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .padding(.vertical, 12)
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
    }
}
