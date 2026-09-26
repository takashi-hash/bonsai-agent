import SwiftUI

/// The assistant's mark in front of its answers: a leaf in the accent color on a light disc of it.
struct AssistantAvatar: View {
    var size: CGFloat = 24

    var body: some View {
        Image(systemName: "leaf.fill")
            .font(.system(size: size * 0.46, weight: .semibold))
            .foregroundStyle(.tint)
            .frame(width: size, height: size)
            .background(.tint.opacity(0.14), in: .circle)
            .accessibilityHidden(true)
    }
}
