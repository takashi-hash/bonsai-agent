import PeerLink
import SwiftUI

/// The settings' 「ほかの Mac」: connecting to the person's other Macs on and off, this Mac's name,
/// the Macs it paired with (with warnings for those whose key changed), and pairing a new one.
struct PeerSettingsSection: View {
    @Bindable var peers: PeerService

    var body: some View {
        Section("ほかの Mac") {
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

    private var pairedMacs: some View {
        LabeledContent("ペアリングした Mac") {
            if peers.pairedPeers.isEmpty {
                Text("まだありません").foregroundStyle(.secondary)
            } else {
                VStack(alignment: .trailing, spacing: 6) {
                    ForEach(peers.pairedPeers, id: \.deviceID) { peer in
                        HStack {
                            Text(peer.name)
                            Text("\(peer.pairedAt.formatted(date: .abbreviated, time: .omitted)) にペアリング")
                                .foregroundStyle(.secondary)
                            Button("取り消す") { peers.unpair(peer) }
                        }
                    }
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
