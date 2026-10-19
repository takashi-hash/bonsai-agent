import AppKit

/// Delays quitting until the current conversation's computation is written (ConversationStorage),
/// so the next launch continues it without reading its history again.
public final class AppDelegate: NSObject, NSApplicationDelegate {
    public func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Task { @MainActor in
            await Composition.saveForQuit()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    public func applicationWillTerminate(_ notification: Notification) {
        MainActor.assumeIsolated { Composition.eraser.finish() }
    }
}
