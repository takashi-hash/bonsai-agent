import PeerLink
import SwiftUI

/// What the settings' 「ほかの Mac」 tab holds: connecting to the person's other Macs on and off,
/// this Mac's name, the Macs it paired with (with warnings for those whose key changed) and whether
/// each one's requests go back without confirmation, and pairing a new one.
struct PeerSettingsSection: View {
    @Bindable var peers: PeerService

    var body: some View {
        Section {
            Toggle("ほかの Mac とつなぐ", isOn: Binding(get: { peers.isOn }, set: { peers.turn($0) }))
            Self.note("同じネットワークにある、あなたのほかの Mac とつなぎます。オンにすると、ローカルネットワークを使ってよいか macOS が聞くので、許可してください。")
            if let problem = peers.problem {
                Text(problem.text).foregroundStyle(.orange)
            }
            if peers.isOn {
                TextField("この Mac の名前", text: $peers.name, prompt: Text(peers.defaultName))
                Self.note("ペアリングするとき、相手の Mac にこの名前が出ます。")
                ForEach(peers.keyChanges, id: \.deviceID) { peer in
                    keyChange(peer)
                }
                pairedMacs
                PairingPanel(peers: peers)
            }
        }
    }

    /// A row for each paired Mac, its name with the day it was paired under it (so neither is cut
    /// short beside the button), and under the row whether its requests go back without
    /// confirmation, with what that lets go.
    @ViewBuilder private var pairedMacs: some View {
        if peers.pairedPeers.isEmpty {
            LabeledContent("ペアリングした Mac") {
                Text("まだありません").foregroundStyle(.secondary)
            }
        } else {
            Text("ペアリングした Mac")
            ForEach(peers.pairedPeers, id: \.deviceID) { peer in
                LabeledContent {
                    Button("取り消す") { peers.unpair(peer) }
                } label: {
                    Text(peer.name)
                    Text("\(peer.pairedAt.formatted(date: .abbreviated, time: .omitted)) にペアリング")
                }
                Toggle(
                    isOn: Binding(
                        get: { peers.returnsWithoutConfirmation.contains(peer.deviceID) },
                        set: { peers.setReturnsWithoutConfirmation($0, for: peer) })
                ) {
                    Text("この Mac からの依頼は確認せずに返す")
                    Text("モデルの答えと、依頼のフォルダ（received の中）に作ったファイルを、あなたが見る前に送ります。")
                }
            }
        }
    }

    private func keyChange(_ peer: PairedPeer) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            Text(
                "「\(peer.name)」の鍵が前と違うため、つなぎませんでした。アプリを入れ直したか、別の Mac がなりすましています。"
                    + "本人の Mac なら、もう一度ペアリングしてください。")
            Spacer()
            Button("閉じる") { peers.dismissKeyChange(of: peer) }
        }
    }

    static func note(_ text: String) -> some View {
        Text(text).font(.callout).foregroundStyle(.secondary)
    }
}
