import SwiftUI

/// A settings tab's content: a grouped Form, as tall as its rows up to a cap past which it scrolls
/// inside (FittedHeight). The Settings window takes the size of the tab it shows, so a short tab
/// leaves no empty space, a long one stays on the screen, and the window changes size with the tab.
/// No background of its own: the window's shows, under the tab bar the system draws in glass.
struct SettingsForm<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        // 560 wide as the window always was. 600 high keeps the window, with its title bar and
        // tabs, on a 13-inch screen.
        FittedHeight(maximum: 600) {
            Form(content: content)
                .formStyle(.grouped)
                .scrollBounceBehavior(.basedOnSize)
        }
        .frame(width: 560)
    }
}
