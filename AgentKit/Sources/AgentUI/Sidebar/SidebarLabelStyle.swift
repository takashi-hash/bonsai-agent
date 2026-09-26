import SwiftUI

/// Every sidebar row's symbol takes the same width, so the text of all rows starts at the same
/// place whatever the symbol's shape.
struct SidebarLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .top, spacing: 8) {
            configuration.icon.frame(width: 20, alignment: .center).padding(.top, 1)
            configuration.title
        }
    }
}
