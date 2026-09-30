import AgentFiles
import SwiftUI

/// The top of a definition's details, the same for every kind: which kind of thing it is and what
/// that kind does, then its name as the window shows it ("@name" for an agent) and its
/// description. The kinds look alike otherwise, so the kind comes first.
struct InfoHeader: View {
    let kind: DefinitionKind
    let name: String
    let description: String

    init(_ definition: some DefinitionFile) {
        kind = type(of: definition).kind
        name = definition.name
        description = definition.description
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: kind.symbol)
                Text(kind.label).fontWeight(.semibold)
                Text("— " + kind.meaning)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            Text(kind.shownName(name)).font(.title3.weight(.semibold))
            Text(description).font(.callout)
        }
    }
}
