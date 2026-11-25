import SwiftUI

/// The sidebar: the conversations, newest first and split by day (今日・昨日・7 日以内・それ以前),
/// with a field to find one by its title or text. Clicking one shows it and starts it again from
/// its history (a request from another Mac is only shown); the context menu removes one. Only
/// conversations live here: the working folders are a toolbar button, agents and skills the
/// ライブラリ window.
struct ConversationSidebar: View {
    let model: ChatModel
    /// What the requests' runs wait for, for their 確認待ち mark.
    let approvals: ApprovalCenter
    @State private var filter = ""

    private var selection: Binding<UUID?> {
        Binding(
            get: { model.shownRequest ?? model.conversations.currentID },
            set: { id in
                if let id { Task { await model.open(id) } }
            })
    }

    var body: some View {
        List(selection: selection) {
            ForEach(model.conversations.groups(matching: filter)) { group in
                Section(group.title) {
                    ForEach(group.records) { record in
                        ConversationRow(record: record, waitsForPerson: waitsForPerson(record))
                            .tag(record.id)
                            .contextMenu {
                                Button("削除", role: .destructive) { Task { await model.delete(record.id) } }
                                    .disabled(!model.canDelete(record))
                            }
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .searchable(text: $filter, placement: .sidebar, prompt: "会話を探す")
        .navigationSplitViewColumnWidth(min: 200, ideal: 240, max: 360)
    }

    private func waitsForPerson(_ record: ConversationRecord) -> Bool {
        record.isRequest && (record.peer?.reply != nil || !approvals.pending(in: record.id).isEmpty)
    }
}
