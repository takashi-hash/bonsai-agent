import SwiftUI

/// The top of a definition's details: which kind of thing it is and what that kind does, then its
/// name and when it is used. The kinds look alike otherwise, so the kind comes first.
struct InfoHeader: View {
    enum Kind {
        case agent
        case skill
        case procedure
        case tool
        case server

        var symbol: String {
            switch self {
            case .agent: "person.crop.circle"
            case .skill: "book"
            case .procedure: "list.bullet.rectangle"
            case .tool: "terminal"
            case .server: "server.rack"
            }
        }

        var label: String {
            switch self {
            case .agent: "エージェント"
            case .skill: "スキル"
            case .procedure: "定型処理"
            case .tool: "ツール"
            case .server: "MCP サーバー"
            }
        }

        var meaning: String {
            switch self {
            case .agent: "頼むと、別の会話で自分のツールを使って仕事をし、報告を返す"
            case .skill: "当てはまる仕事のとき、手順として会話に読み込まれる"
            case .procedure: "決まった手順をアプリが順に進める。モデルに頼むのは短い部分だけ"
            case .tool: "決まったコマンドを実行する。子のエージェントの tools に名前を書くと使える"
            case .server: "起動するとツールの一覧を返す。子の tools にそのツールの名前を書くと使える"
            }
        }
    }

    let kind: Kind
    let name: String
    let description: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: kind.symbol)
                Text(kind.label).fontWeight(.semibold)
                Text("— " + kind.meaning)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            Text(name).font(.title3.weight(.semibold))
            Text(description).font(.callout)
        }
    }
}
