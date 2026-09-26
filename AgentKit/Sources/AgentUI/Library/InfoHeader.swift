import SwiftUI

/// The top of a definition's details: which kind of thing it is and what that kind does, then its
/// name and when it is used. Agents and skills look alike otherwise, so the kind comes first.
struct InfoHeader: View {
    enum Kind {
        case agent
        case skill

        var symbol: String { self == .agent ? "person.crop.circle" : "book" }
        var label: String { self == .agent ? "エージェント" : "スキル" }
        var meaning: String {
            self == .agent ? "頼むと、別の会話で自分のツールを使って仕事をし、報告を返す" : "当てはまる仕事のとき、手順として会話に読み込まれる"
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
