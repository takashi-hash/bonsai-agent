import SwiftUI

/// Asks the person whether a request's answer goes back to the Mac that asked: the reply as the
/// conversation shows it and the files that would go with it, with 送らない and 送る. Nothing else of
/// the run leaves the Mac. Glass like the approval cards, its symbol the only color.
struct ReturnCard: View {
    let peerName: String
    let reply: PeerReply
    let answer: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Image(systemName: "paperplane.fill").font(.title3).foregroundStyle(.orange).frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(peerName) にこの答えを送りますか").font(.headline)
                    Text("\(Int(IncomingRequests.replyTimeout / 60)) 分たつと送らずに終わります").font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 12)
                Button("送らない") { answer(false) }
                Button("送る") { answer(true) }.buttonStyle(.borderedProminent)
            }
            // The whole reply is the answer above in the conversation; the card shows its start.
            Text(reply.text.isEmpty ? "（答えの文はありません）" : reply.text)
                .font(.callout).lineLimit(6).textSelection(.enabled)
                .padding(.leading, 36)
            ForEach(reply.files, id: \.self) { file in
                Label((file.path as NSString).abbreviatingWithTildeInPath, systemImage: "doc")
                    .font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                    .padding(.leading, 36)
            }
        }
        .buttonStyle(.bordered)
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .padding(.vertical, 12)
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
    }
}
