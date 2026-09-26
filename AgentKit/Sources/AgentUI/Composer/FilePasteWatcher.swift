import AppKit

/// ⌘V with files on the pasteboard (copied in the Finder) puts their paths into the composer, as a
/// drop does; the text field itself would paste only their names. Watches the app's key presses
/// while the chat is on screen and takes only that one; every other paste goes on as usual.
@MainActor
final class FilePasteWatcher {
    /// Set by the chat view: the paths go in only while the composer has the focus.
    var isComposerFocused = false
    private var monitor: Any?

    /// - insert: given the files on the pasteboard when ⌘V is pressed.
    init(insert: @escaping @MainActor ([URL]) -> Void) {
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command, event.charactersIgnoringModifiers == "v"
            else { return event }
            // Local monitors are called on the main thread.
            let taken = MainActor.assumeIsolated { () -> Bool in
                guard let self, self.isComposerFocused else { return false }
                let files = Self.files(on: NSPasteboard.general)
                guard !files.isEmpty else { return false }
                insert(files)
                return true
            }
            return taken ? nil : event
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    /// The files a pasteboard holds (what the Finder puts there for copied files); none for text.
    static func files(on pasteboard: NSPasteboard) -> [URL] {
        (pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
    }
}
