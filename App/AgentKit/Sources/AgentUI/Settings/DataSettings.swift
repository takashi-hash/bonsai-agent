import SwiftUI

/// The settings' 「データ」 tab: erasing the app's data from this Mac (EraseDataView) and the steps to
/// uninstall it (UninstallHelpView), each in its own window. Here because settings is where people
/// look first to remove an app's data (docs/uninstall.md 3.1).
struct DataSettings: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        SettingsForm {
            Section {
                HStack {
                    Button("アプリのデータを消す…") { openWindow(id: EraseDataView.windowID) }
                    Button("アンインストールのしかた") { openWindow(id: UninstallHelpView.windowID) }
                }
                Text("会話・モデル・定義ファイルなどを、この Mac から消せます。アプリをゴミ箱に入れただけでは消えません。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
