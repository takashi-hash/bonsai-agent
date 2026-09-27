import SwiftUI

/// The bottom of the ライブラリ list: reads the definition files again (a file edited by hand
/// shows at once, with its problems), and says when what is shown differs from what the
/// conversation started with, which counts from the next conversation.
struct ReloadBar: View {
    let directory: AgentDirectory
    @State private var isReloading = false

    var body: some View {
        HStack(spacing: 8) {
            Button {
                isReloading = true
                Task {
                    await directory.reload()
                    isReloading = false
                }
            } label: {
                Label("定義を読み直す", systemImage: "arrow.clockwise")
            }
            .disabled(isReloading)
            .help("ファイルを読み直して、この窓に映す（直したものの問題もここで分かる）")
            if directory.differsFromConversation {
                Text("変更あり · 次の会話から")
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.orange.opacity(0.15), in: Capsule())
                    .help("今の会話は始めたときの定義のまま。新しい会話から変更が使われる")
            }
            Spacer(minLength: 0)
        }
        .controlSize(.small)
        .padding(10)
        .background(.bar)
    }
}
