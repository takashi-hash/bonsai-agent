import SwiftUI

/// The settings' 「確認」 tab: how the person is asked before the agent does what a card asks about
/// (ApprovalMode, which ApprovalCenter reads at each card), as a list of the choices each with its
/// line of what it does, as system settings show theirs; where what went ahead without asking
/// shows; and for すべて自動 what it exposes: text the person never wrote can then send commands and
/// forms on.
struct ApprovalSettings: View {
    @AppStorage(ApprovalMode.key) private var mode = ApprovalMode.askEachTime

    var body: some View {
        SettingsForm {
            Section {
                Picker("確認の仕方", selection: $mode) {
                    ForEach(ApprovalMode.allCases) { mode in
                        // Two lines in each choice also stack the choices, one under another.
                        VStack(alignment: .leading, spacing: 2) {
                            Text(mode.title)
                            Text(mode.detail).font(.callout).foregroundStyle(.secondary)
                        }
                        .tag(mode)
                    }
                }
                .pickerStyle(.radioGroup)
                Text("聞かずに進めたものは、会話に「自動で許可」と出ます。ほかの Mac からの依頼にも効きます。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                if mode == .approveEverything {
                    HStack(alignment: .firstTextBaseline) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                        Text("ウェブページやほかの Mac から来た文の指示で、コマンドの実行やフォームの送信があなたを通さずに進むことがあります。")
                    }
                }
            }
        }
    }
}
