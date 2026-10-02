import SwiftUI

/// A table: a bold header row, then the rows with a line between them. Short rows are padded so
/// every row has the same number of cells.
struct MarkdownTableView: View {
    let header: [AttributedString]
    let rows: [[AttributedString]]

    var body: some View {
        let columns = max(header.count, rows.map(\.count).max() ?? 0)
        Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow {
                ForEach(0..<columns, id: \.self) { column in
                    cell(header, column).font(.system(size: 13, weight: .semibold))
                }
            }
            .background(Theme.panel)
            ForEach(rows.indices, id: \.self) { row in
                Divider()
                GridRow {
                    ForEach(0..<columns, id: \.self) { column in
                        cell(rows[row], column).font(.system(size: 13))
                    }
                }
            }
        }
        .clipShape(.rect(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.hairline))
    }

    private func cell(_ cells: [AttributedString], _ column: Int) -> some View {
        Text(column < cells.count ? cells[column] : AttributedString())
            .textSelection(.enabled)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
