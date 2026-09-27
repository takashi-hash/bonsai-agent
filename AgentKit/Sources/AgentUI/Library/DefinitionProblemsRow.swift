import AgentFiles
import SwiftUI

/// The definition files of one kind that could not be used; a click shows each one with the reason.
struct DefinitionProblemsRow: View {
    let problems: [DefinitionProblem]
    @State private var showsDetails = false

    var body: some View {
        Button {
            showsDetails = true
        } label: {
            Label("使えないファイル: \(problems.count)", systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showsDetails, arrowEdge: .trailing) {
            VStack(alignment: .leading, spacing: 8) {
                Text("直して「定義を読み直す」を押すとここで確かめられます。新しい会話から使われます").font(.caption).foregroundStyle(.secondary)
                ForEach(problems, id: \.file) { problem in
                    Text(problem.description).font(.callout).textSelection(.enabled)
                }
            }
            .padding(14)
            .frame(width: 380, alignment: .leading)
        }
    }
}
