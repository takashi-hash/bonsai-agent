import AppKit

/// Makes room for the web page beside the chat: widens the window when it is too narrow for both,
/// keeping it on the screen. Done on the next turn of the run loop and without animation: resizing
/// from inside a SwiftUI update lays the window out while its toolbar is still changing (AppKit
/// stops the app for it), and an animated resize leaves the split view's columns misplaced.
@MainActor
enum WindowWidth {
    static func ensure(atLeast width: CGFloat) {
        DispatchQueue.main.async {
            guard let window = NSApp.keyWindow ?? NSApp.mainWindow, window.frame.width < width else { return }
            var frame = window.frame
            frame.size.width = width
            if let screen = window.screen?.visibleFrame, frame.maxX > screen.maxX {
                frame.origin.x = max(screen.minX, screen.maxX - width)
            }
            window.setFrame(frame, display: true)
        }
    }
}
