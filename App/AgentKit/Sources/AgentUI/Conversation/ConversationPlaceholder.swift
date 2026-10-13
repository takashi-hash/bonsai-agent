import SwiftUI

/// What the conversation shows before its first message: that the model is loading, that it could
/// not be loaded, or a greeting with a few things to try.
struct ConversationPlaceholder: View {
    let status: ChatModel.Status
    let onRetry: () -> Void
    let onSuggestion: (String) -> Void

    static let suggestions = ["作業フォルダの中身を教えて", "このフォルダの資料を3行でまとめて", "@web 明日の横浜の天気"]

    var body: some View {
        VStack(spacing: 12) {
            AssistantAvatar(size: 56).padding(.bottom, 6)
            switch status {
            case .loading:
                Text("モデルを読み込んでいます…").font(.title3).foregroundStyle(.secondary)
                ProgressView().controlSize(.small)
            case .needsModel:
                // Normally ModelSetupView covers this; without one, the retry is all there is.
                Text("モデルがありません").font(.title2.weight(.semibold))
                Button("もう一度読み込む", action: onRetry).buttonStyle(.borderedProminent).padding(.top, 4)
            case .failed(let message):
                Text("モデルを読み込めませんでした").font(.title2.weight(.semibold))
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .textSelection(.enabled)
                    .frame(maxWidth: 480)
                Button("もう一度読み込む", action: onRetry).buttonStyle(.borderedProminent).padding(.top, 4)
            case .ready:
                Text("何をしましょうか？").font(.title2.weight(.semibold))
                Text("作業フォルダのファイルを読む・書く、ウェブで調べる、エージェントに頼む")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    ForEach(Self.suggestions, id: \.self) { suggestion in
                        Button(suggestion) { onSuggestion(suggestion) }
                    }
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .padding(.top, 8)
            }
        }
        .padding(32)
    }
}
