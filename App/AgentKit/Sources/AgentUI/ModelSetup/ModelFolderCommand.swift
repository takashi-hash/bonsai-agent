import AppKit
import SwiftUI

/// The app menu's モデルのフォルダを表示: shows the model's folder selected in the Finder, so it can
/// be copied to another Mac (the setup screen there says to look here). The folder lives in the
/// library, which the Finder hides.
public struct ModelFolderCommand: View {
    private let folder: () -> URL

    /// - folder: the folder the app loads the model from, read when the item is chosen.
    public init(folder: @escaping () -> URL) {
        self.folder = folder
    }

    public var body: some View {
        Button("モデルのフォルダを表示") {
            let folder = folder()
            if FileManager.default.fileExists(atPath: folder.path) {
                NSWorkspace.shared.activateFileViewerSelecting([folder])
            } else {
                NSWorkspace.shared.open(folder.deletingLastPathComponent())
            }
        }
    }
}
