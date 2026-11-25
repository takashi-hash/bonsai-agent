public import SwiftUI

/// The ライブラリ window's identity and its Window menu item (⌘L), which opens it.
public enum LibraryWindow {
    public static let id = "library"

    /// The menu item; a view, because opening a window needs the environment.
    public struct Command: View {
        @Environment(\.openWindow) private var openWindow

        public init() {}

        public var body: some View {
            Button("ライブラリ") { openWindow(id: LibraryWindow.id) }.keyboardShortcut("l")
        }
    }
}
