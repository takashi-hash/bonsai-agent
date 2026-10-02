import SwiftUI

/// The few colors the chat uses besides the system's. One hue: the accent color stands for the
/// person and the assistant alike and for actions (the person's bubble, the assistant's mark, the
/// send button, links, the main folder) and is the light behind the conversation. Everything else
/// is a neutral drawn from the text color, so it fits light and dark mode alike, and the screen
/// stays calm. Warnings use the system orange, on their symbol only.
///
/// Color lives in the content layer on purpose: Liquid Glass shows its depth by lensing what lies
/// beneath it, and over a plain white or black sheet the sidebar, the toolbar and the composer look
/// flat. The content itself is never glass.
enum Theme {
    /// Light on the top edge of the person's bubble, over the accent color.
    static let sheen = LinearGradient(colors: [.white.opacity(0.18), .clear], startPoint: .top, endPoint: .bottom)
    /// Surfaces inside the content: tool rows, code blocks, table headers, badges.
    static let panel = Color.primary.opacity(0.045)
    /// Borders of tables and the bar of a quote.
    static let hairline = Color.primary.opacity(0.12)
}
