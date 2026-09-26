import SwiftUI

/// The row that folds the agents or skills the parent's lists do not show: "ほか 135", with a
/// chevron that turns when they are shown. The whole row toggles, like the other action rows.
struct FoldRow: View {
    let count: Int
    @Binding var isExpanded: Bool

    var body: some View {
        Button {
            isExpanded.toggle()
        } label: {
            Label("ほか \(count)", systemImage: isExpanded ? "chevron.down" : "chevron.right")
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .help(isExpanded ? "一覧に載っていないものを畳む" : "一覧に載っていないものを見る。@名前 や /名前 で使える")
    }
}
