import AgentFiles
import SwiftUI

/// The top of a definition's details: which kind of thing it is and what that kind does, then its
/// name and when it is used. The kinds look alike otherwise, so the kind comes first.
struct InfoHeader: View {
    let kind: DefinitionKind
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
