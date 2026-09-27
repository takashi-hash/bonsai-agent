import AgentFiles
import SwiftUI

/// One step in the new-procedure form: its number, the kind (a menu of the seven), for a 子に頼む
/// the child to ask (a menu of the agents), the buttons that move it up or down or take it out,
/// and on its own line what goes after the colon, with what that is under it.
struct ProcedureStepRow: View {
    let number: Int
    @Binding var draft: ProcedureStepDraft
    /// The children a 子に頼む can name.
    let agents: [String]
    let canMoveUp: Bool
    let canMoveDown: Bool
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void
    let onRemove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text("\(number).").font(.callout.weight(.medium)).frame(width: 24, alignment: .trailing)
                Picker("種類", selection: $draft.kind) {
                    ForEach(ProcedureStep.Kind.allCases, id: \.self) { kind in
                        Text(kind.rawValue).tag(kind)
                    }
                }
                .labelsHidden()
                .fixedSize()
                if draft.kind == .askAgent {
                    if agents.isEmpty {
                        Text("エージェントがありません").font(.caption).foregroundStyle(.secondary)
                    } else {
                        Picker("相手", selection: $draft.agent) {
                            ForEach(agents, id: \.self) { agent in
                                Text("@\(agent)").tag(agent)
                            }
                        }
                        .labelsHidden()
                        .fixedSize()
                    }
                }
                Spacer(minLength: 0)
                Group {
                    Button("上へ", systemImage: "chevron.up", action: onMoveUp).disabled(!canMoveUp).help("上の段と入れ替える")
                    Button("下へ", systemImage: "chevron.down", action: onMoveDown).disabled(!canMoveDown).help("下の段と入れ替える")
                    Button("消す", systemImage: "minus.circle", action: onRemove).help("この段を消す")
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
            }
            .controlSize(.small)
            VStack(alignment: .leading, spacing: 3) {
                TextField(draft.kind.placeholder, text: $draft.text).textFieldStyle(.roundedBorder).font(.callout)
                Text(draft.kind.hint).font(.caption).foregroundStyle(.secondary)
            }
            .padding(.leading, 30)
        }
        .onChange(of: draft.kind, initial: true) { _, kind in
            if kind == .askAgent, draft.agent.isEmpty { draft.agent = agents.first ?? "" }
        }
    }
}
