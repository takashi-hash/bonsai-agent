import SwiftUI

/// The frame of a page in the ライブラリ window's detail (a definition's details, the overview):
/// padded, no wider than reads well, and at the leading edge of the space.
struct InfoPage: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(24)
            .frame(maxWidth: 560, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension View {
    func infoPage() -> some View {
        modifier(InfoPage())
    }
}
