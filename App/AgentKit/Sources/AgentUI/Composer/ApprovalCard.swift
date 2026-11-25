import SwiftUI
import ToolKit

/// Asks the person to allow or cancel one operation: what, on what, and why, with the two
/// answers beside it. Its title is why it appears when the request says (`reason`, a change after
/// untrusted text), with what will be done under the target; otherwise what will be done. Only its
/// symbol is colored, so it asks without shouting.
struct ApprovalCard: View {
    let request: ApprovalRequest
    let answer: (Bool) -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "hand.raised.fill").font(.title3).foregroundStyle(.orange).frame(width: 24)
            VStack(alignment: .leading, spacing: 3) {
                Text(request.reason ?? request.action).font(.headline)
                Text(request.target).font(.callout.monospaced()).textSelection(.enabled)
                if request.reason != nil {
                    Text(request.action).font(.caption).foregroundStyle(.secondary)
                }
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
