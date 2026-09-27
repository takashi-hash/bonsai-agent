import SwiftUI

/// Rows of a name and a value the person adds and takes out: a procedure's inputs (key and
/// default) or a tool's parameters (name and what to pass).
struct NameValueList: View {
    struct Pair: Identifiable {
        let id = UUID()
        var name = ""
        var value = ""

        /// The row's words trimmed: nil for a row left empty, and a problem for a value without a
        /// name (the file's reader could not find it). `what` names the row's kind: "入力", "引数".
        func trimmed(_ what: String) throws -> (name: String, value: String)? {
            let name = name.trimmingCharacters(in: .whitespaces)
            let value = value.trimmingCharacters(in: .whitespaces)
            if name.isEmpty && value.isEmpty { return nil }
            guard !name.isEmpty else { throw CreationProblem("\(what)の名前を入れてください（「\(value)」の行）") }
            return (name, value)
        }
    }

    @Binding var pairs: [Pair]
    let namePlaceholder: String
    let valuePlaceholder: String
    /// "入力を足す", "引数を足す"
    let addTitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !pairs.isEmpty {
                Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 8, verticalSpacing: 6) {
                    ForEach($pairs) { $pair in
                        GridRow {
                            TextField(namePlaceholder, text: $pair.name).font(.callout.monospaced()).frame(width: 120)
                            TextField(valuePlaceholder, text: $pair.value).font(.callout)
                            Button("消す", systemImage: "minus.circle") { pairs.removeAll { $0.id == pair.id } }
                                .labelStyle(.iconOnly)
                                .buttonStyle(.borderless)
                                .foregroundStyle(.secondary)
                                .help("この行を消す")
                        }
                    }
                }
                .textFieldStyle(.roundedBorder)
            }
            Button(addTitle, systemImage: "plus") { pairs.append(Pair()) }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .font(.callout)
        }
    }
}
