import SwiftUI

/// The 常時 line in a definition's details: whether the parent's list shows it, from the next
/// conversation on. Off, it is still there to be called by name (the hint says how). One more can
/// be listed only while the list has room (the directory says whether it has).
struct ListedRow: View {
    let isListed: Bool
    let hasRoom: Bool
    let listedCount: Int
    let limit: Int
    /// How to call it when it is not listed: "@web で頼める", "/weather で使える".
    let hint: String
    let onChange: @MainActor (Bool) -> Void

    private var isFull: Bool { !isListed && !hasRoom }

    var body: some View {
        InfoRow(label: "常時") {
            VStack(alignment: .leading, spacing: 3) {
                Toggle("親の一覧に載せる（モデルが自分で選べる）", isOn: Binding(get: { isListed }, set: onChange))
                    .disabled(isFull)
                Text(isFull ? "常時は \(limit) 個まで（いま \(listedCount) 個）。どれかを外してください" : "新しい会話から。載せなくても \(hint)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
