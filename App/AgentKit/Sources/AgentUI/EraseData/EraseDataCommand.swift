import SwiftUI

/// The app menu's アプリのデータを消す…: opens EraseDataView.
public struct EraseDataCommand: View {
    @Environment(\.openWindow) private var openWindow

    public init() {}

    public var body: some View {
        Button("アプリのデータを消す…") { openWindow(id: EraseDataView.windowID) }
    }
}
