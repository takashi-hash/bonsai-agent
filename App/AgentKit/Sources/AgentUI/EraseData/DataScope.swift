/// How much of the app's data "アプリのデータを消す" removes (docs/uninstall.md 3.1).
public enum DataScope: CaseIterable, Sendable, Identifiable {
    /// The model, to free its 8 GB; the setup screen asks for it at the next launch.
    case model
    /// The conversations and what the app keeps for a while (copies of edited files, caches, the
    /// browser's data), and the keys for other Macs (whoever holds them reaches the paired Macs as
    /// this Mac); definitions, settings and the model stay.
    case conversations
    /// All of it, before the app goes to the Trash.
    case everything

    public var id: Self { self }

    var title: String {
        switch self {
        case .model: "モデルだけ"
        case .conversations: "会話と一時データ"
        case .everything: "すべて"
        }
    }

    var detail: String {
        switch self {
        case .model: "ディスクを空けたいとき。次に起動すると、モデルの入れ方の案内が出ます。"
        case .conversations: "会話・書き換え前の写し・キャッシュ・アプリの中のブラウザのデータ・ほかの Mac とつなぐ鍵（ペアリングはやり直しになります）。個人情報をこの Mac から消したいときや、Mac を人に渡す前に。定義ファイル・設定・モデルは残します。"
        case .everything: "上のすべてに加えて、モデル・定義ファイル・設定。アプリをゴミ箱に入れる前に。"
        }
    }
}
