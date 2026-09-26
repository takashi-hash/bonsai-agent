import AppKit

/// Brings the chat window to the front, for the ライブラリ window's "@name で頼む", "/name で使う" and 実行.
@MainActor
enum ChatWindow {
    static let title = "Bonsai Agent"

    static func activate() {
        NSApp.activate()
        NSApp.windows.first { $0.title == title }?.makeKeyAndOrderFront(nil)
    }
}
