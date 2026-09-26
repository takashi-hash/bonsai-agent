import AppKit

/// When the composer's field is focused by code (after a drop, the field having been disabled during
/// the drag), AppKit selects all its text, and typing would replace the dropped path. This puts the
/// caret after the text instead, once the field is the window's first responder again (the focus
/// takes effect after the current update; a few turns of the run loop are tried).
enum ComposerCaret {
    static func moveToEnd(attempts: Int = 5) {
        DispatchQueue.main.async {
            if let editor = NSApp.keyWindow?.firstResponder as? NSTextView {
                editor.setSelectedRange(NSRange(location: editor.string.utf16.count, length: 0))
            } else if attempts > 1 {
                moveToEnd(attempts: attempts - 1)
            }
        }
    }
}
