import SwiftUI

/// Pairing a new Mac, in the settings' 「ほかの Mac」 tab, as PairingState says where it is: the two
/// ways to start, waiting (with the window's time left, or the typed address to fall back on), the
/// code to compare (PairingCode), and what came of it.
struct PairingPanel: View {
    let peers: PeerService
    @State private var address = ""

    private var flow: PairingFlow { peers.pairing }

    var body: some View {
        switch flow.state {
        case .idle:
            HStack {
                Button("この Mac を見つけてもらう") { peers.beFound() }
                Button("近くの Mac とペアリング") { peers.pairNearby() }
            }
            .disabled(peers.port == nil)
            PeerSettingsSection.note("片方の Mac で［この Mac を見つけてもらう］を押してから、もう片方で［近くの Mac とペアリング］を押します。")
        case .waiting(.toBeFound(let closesAt, let addresses)):
            waiting("受付中です。もう片方の Mac で［近くの Mac とペアリング］を押してください。", until: closesAt)
            if !addresses.isEmpty {
                PeerSettingsSection.note("見つからないときは、相手の Mac でこのどれかを入れてください: \(addresses.joined(separator: "、"))")
            }
        case .waiting(.searching):
            waiting("受付中の Mac を探しています…")
            HStack {
                TextField("IP アドレス:ポート", text: $address, prompt: Text("192.168.1.5:52341"))
                Button("つなぐ") { peers.pair(at: address) }.disabled(address.isEmpty)
            }
            PeerSettingsSection.note("見つからないときは、相手の Mac の受付に出ている「IP アドレス:ポート」を入れてください。")
        case .waiting(.connecting):
            waiting("つないでいます…")
        case .codeShown(let code, let peerName, let replacing):
            PairingCode(code: code, question: "「\(peerName)」の画面にも同じ番号が出ていますか？", replacing: replacing)
            HStack {
                Spacer()
                Button("違う") { flow.reject() }
                Button("一致している") { flow.confirm() }
            }
        case .confirming(let code, let peerName):
            PairingCode(code: code, question: nil, replacing: nil)
            waiting("「\(peerName)」で［一致している］が押されるのを待っています…")
        case .confirmed(let peerName):
            finished("「\(peerName)」とペアリングしました。")
        case .rejected:
            finished("ペアリングしませんでした。")
        case .failed(let problem):
            finished(problem.text, isProblem: true)
        }
    }

    /// A line with a spinner, the time left when there is a limit, and a button that ends it.
    private func waiting(_ text: String, until closesAt: Date? = nil) -> some View {
        HStack {
            ProgressView().controlSize(.small)
            Text(text)
            Spacer()
            if let closesAt {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(Duration.seconds(max(0, closesAt.timeIntervalSince(context.date))).formatted(.time(pattern: .minuteSecond)))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            Button(closesAt == nil ? "やめる" : "閉じる") { flow.close() }
        }
    }

    private func finished(_ text: String, isProblem: Bool = false) -> some View {
        HStack {
            Text(text).foregroundStyle(isProblem ? AnyShapeStyle(.orange) : AnyShapeStyle(.primary))
            Spacer()
            Button("OK") { flow.close() }
        }
    }
}
