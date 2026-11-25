import SwiftUI

/// The settings' 「一般」 tab: where the model is (ModelSettingsSection), and how long a conversation
/// grows before it is summed up (Compaction.limit, from the lengths in CompactionLength).
struct GeneralSettings: View {
    let modelSetup: ModelSetup
    @AppStorage(Compaction.limitKey) private var compactAt = Compaction.defaultLimit

    var body: some View {
        SettingsForm {
            ModelSettingsSection(modelSetup: modelSetup)
            Section("会話") {
                Picker("会話を整理する長さ", selection: $compactAt) {
                    ForEach(CompactionLength.allCases) { length in
                        Text("\(length.title)（\(length.rawValue.formatted()) トークン）").tag(length.rawValue)
                    }
                    if CompactionLength(rawValue: compactAt) == nil {
                        Text("今の値（\(compactAt.formatted()) トークン）").tag(compactAt)
                    }
                }
                Text((CompactionLength(rawValue: compactAt)?.detail ?? "")
                    + "この長さを超えると、それまでの話を短くまとめて新しい会話で続けます。次の答えから変わります。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
