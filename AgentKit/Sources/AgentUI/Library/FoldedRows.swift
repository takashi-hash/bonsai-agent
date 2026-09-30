/// How the ライブラリ list arranges a kind the parent's list shows some of (agents, skills): the
/// listed ones first and the others folded under "ほか n"; while the list is filtered, every match
/// in one list with nothing folded. The 常時 mark goes on the listed ones only while some are not
/// listed, so a small setup (all of them listed) stays plain.
struct FoldedRows<Entry: Identifiable> {
    struct Row: Identifiable {
        let entry: Entry
        /// Whether the row carries the 常時 mark.
        let isTagged: Bool
        var id: Entry.ID { entry.id }
    }

    /// The rows always shown, in order.
    let shown: [Row]
    /// The ones under "ほか n" (never marked); empty when nothing is folded.
    let folded: [Entry]

    /// - matches: every match while the list is filtered, nil while it is not.
    init(listed: [Entry], others: [Entry], matches: [Entry]?) {
        let marks = !others.isEmpty
        if let matches {
            let listed = Set(listed.map(\.id))
            shown = matches.map { Row(entry: $0, isTagged: marks && listed.contains($0.id)) }
            folded = []
        } else {
            shown = listed.map { Row(entry: $0, isTagged: marks) }
            folded = others
        }
    }
}
