import SwiftUI

/// One line of a definition's details: a short label, then the value. Aligned at the top, so a
/// label sits beside the first line of a long value too.
struct InfoRow<Content: View>: View {
    let label: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(label).font(.caption).foregroundStyle(.secondary).frame(width: 64, alignment: .trailing).padding(.top, 2)
            content().frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
