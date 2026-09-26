import SwiftUI

/// The light behind the conversation: a soft glow of the accent color from the top edge, fading into
/// the window's own background by the bottom, and continued (mirrored and blurred) under the
/// toolbar, and under the sidebar when the system lets sidebars float over the content (macOS 27
/// keeps them at the window's edge unless the person prefers the floating look), so the glass
/// floats over the content instead of sitting beside it. It is what the glass has to work with:
/// the toolbar, the sidebar and the composer lens what lies beneath them, and over a plain sheet
/// they look flat. Content, not glass, and it does not move. The glow is wide on purpose: what
/// continues under an edge is a mirror of the strip beside it.
struct AmbientBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        EllipticalGradient(
            colors: [.accentColor.opacity(colorScheme == .dark ? 0.28 : 0.16), .clear],
            center: .top, startRadiusFraction: 0, endRadiusFraction: 1
        )
        .backgroundExtensionEffect()
    }
}
