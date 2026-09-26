import AppKit

/// Brings the chat window to the front, for the ライブラリ window's "@name で頼む" and "/name で使う".
@MainActor
enum ChatWindow {
    static let title = "Bonsai Agent"

    static func activate() {
        NSApp.activate()
        NSApp.windows.first { $0.title == title }?.makeKeyAndOrderFront(nil)
    }
}
