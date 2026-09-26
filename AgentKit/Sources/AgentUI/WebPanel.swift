import AppKit
import SwiftUI
import WebKit

/// The page the agent has open, beside the chat: the person sees what it reads
/// and does, and can use the page themselves (for example to sign in, which the agent never does).
struct WebPanel: View {
    let page: WebPage
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "globe").foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 1) {
                    Text(page.title.isEmpty ? "ページ" : page.title).lineLimit(1)
                    if let url = page.url {
                        Text(url.absoluteString).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    }
                }
                Spacer()
                if page.isLoading {
                    ProgressView().controlSize(.small)
                }
                if let url = page.url {
                    Button("ブラウザで開く", systemImage: "safari") { NSWorkspace.shared.open(url) }
                        .help("このページを普段のブラウザで開く")
                }
                Button("閉じる", systemImage: "xmark", action: onClose).help("パネルを閉じる")
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .font(.callout)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            Divider()
            WebView(page)
        }
    }
}
