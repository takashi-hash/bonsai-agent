import AppKit
import SwiftUI

/// A request this conversation sent another Mac, as one card: to whom (and that the agent sent it,
/// when it did), the first line of what was asked, where it stands (依頼中, 順番待ち, 作業中, then
/// how it ended) and the time since it was sent, with 取り消す while it waits, and the files that
/// went with it (they go without a card, so the card shows them). A result shows the other Mac's reply under its name, laid
/// out as Markdown but never acted on (its links open nothing), and the files that came, each shown
/// in the Finder when clicked. A neutral panel like the procedure cards.
struct AskedRow: View {
    let name: String
    let task: String
    /// Where it stands; nil only if its record lost it.
    let session: AskingSession?
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: "desktopcomputer").foregroundStyle(.secondary).frame(width: 16)
                Text(session?.byAgent == true ? "エージェントから \(name) への依頼" : "\(name) への依頼").font(.callout.weight(.medium))
                if let session {
                    Text(Self.state(session.state)).font(.callout).foregroundStyle(.secondary)
                    elapsed(session)
                }
                Spacer(minLength: 0)
                if session?.isOpen == true {
                    Button("取り消す", action: onCancel).buttonStyle(.borderless).font(.callout)
                }
            }
            Text(task.split(whereSeparator: \.isNewline).first.map(String.init) ?? task)
                .font(.callout).foregroundStyle(.secondary).lineLimit(1).textSelection(.enabled).padding(.leading, 24)
            if let sent = session?.sentFiles {
                Text("添付: " + sent.joined(separator: "、"))
                    .font(.caption).foregroundStyle(.secondary).lineLimit(2).textSelection(.enabled).padding(.leading, 24)
            }
            if case .ended(.result(let text, let files))? = session?.state {
                reply(text, files: files)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.panel, in: .rect(cornerRadius: 12))
        .padding(.leading, 36)
    }

    /// The other Mac's reply under its name, and its files.
    private func reply(_ text: String, files: [URL]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(name) からの返事").font(.caption).foregroundStyle(.secondary)
            MarkdownView(text: text)
                // Text from the other Mac is shown, never acted on.
                .environment(\.openURL, OpenURLAction { _ in .discarded })
            ForEach(files, id: \.self) { file in
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([file])
                } label: {
                    Label(file.lastPathComponent, systemImage: "doc")
                }
                .buttonStyle(.link)
                .font(.callout)
                .help("Finder で表示")
            }
        }
        .padding(.leading, 24)
    }

    /// The time since it was sent: counting while it waits, fixed once it ended.
    @ViewBuilder
    private func elapsed(_ session: AskingSession) -> some View {
        if let endedAt = session.endedAt {
            Text(Self.duration(endedAt.timeIntervalSince(session.sentAt))).font(.caption).foregroundStyle(.tertiary)
        } else {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text(Self.duration(context.date.timeIntervalSince(session.sentAt))).font(.caption).foregroundStyle(.tertiary)
            }
        }
    }

    private static func state(_ state: AskingSession.State) -> String {
        switch state {
        case .sending: "依頼中"
        case .progressing(.submitted): "順番待ち"
        case .progressing(.working): "作業中"
        case .ended(.result): "届きました"
        case .ended(.failure(.declined)), .ended(.failure(.busy)): "断られました"
        case .ended(.failure(.timedOut)): "時間切れ"
        case .ended(.failure(.canceled)): "取り消しました"
        case .ended(.failure(.failed)): "失敗しました"
        }
    }

    /// "12 秒", "3 分 4 秒"
    private static func duration(_ seconds: TimeInterval) -> String {
        let whole = max(0, Int(seconds))
        return whole < 60 ? "\(whole) 秒" : "\(whole / 60) 分 \(whole % 60) 秒"
    }
}
