public import SwiftUI

/// The Help menu's アンインストールのしかた (docs/uninstall.md 3.2): how to remove the app, and
/// where its data stays when only the app went to the Trash (~/Library is hidden in the Finder,
/// so the way to open it is part of the steps).
public struct UninstallHelpView: View {
    public static let windowID = "uninstall-help"

    /// Where the app keeps its data (AppDataErasing.locations).
    private let places: [URL]
    @Environment(\.openWindow) private var openWindow

    public init(places: [URL]) {
        self.places = places
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("アンインストールのしかた").font(.title2.weight(.semibold))
            Text("1. ［Bonsai Agent］＞［設定…］の「データ」タブで［アプリのデータを消す…］を押し、「すべて」を選んで消します（会話・モデル・定義ファイル・設定・ほかの Mac とつなぐ鍵）。")
            Button("アプリのデータを消す…") { openWindow(id: EraseDataView.windowID) }
                .padding(.leading, 18)
            Text("2. アプリを終了し、アプリケーションフォルダから Bonsai Agent をゴミ箱に入れます。")
            Text("アプリを先に消してしまったときは、Finder で［移動］＞［フォルダへ移動…］を選び、次の場所を入れて開き、消してください。")
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 4) {
                ForEach(places, id: \.self) { place in
                    Text(place.tildePath).font(.callout.monospaced()).textSelection(.enabled)
                }
            }
            .padding(10)
            .background(Theme.panel, in: .rect(cornerRadius: 8))
            Text("ほかの Mac とつないだことがあれば、「キーチェーンアクセス」で「Bonsai Agent」を検索し、出てきた項目も削除してください。")
                .foregroundStyle(.secondary)
            Text("作業フォルダの中のファイルは、あなたのファイルなので、アプリを消しても残ります。")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(24)
        .frame(width: 560, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// The Help menu's item that opens UninstallHelpView.
public struct UninstallHelpCommand: View {
    @Environment(\.openWindow) private var openWindow

    public init() {}

    public var body: some View {
        Button("アンインストールのしかた") { openWindow(id: UninstallHelpView.windowID) }
    }
}
