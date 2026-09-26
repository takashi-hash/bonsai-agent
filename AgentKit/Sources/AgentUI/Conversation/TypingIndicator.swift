import SwiftUI

/// Three dots that pulse in turn where the answer will appear, while the model is thinking or a
/// tool is running.
struct TypingIndicator: View {
    @State private var lit = 0

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            AssistantAvatar()
            HStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { index in
                    Circle().fill(.secondary).frame(width: 6, height: 6).opacity(lit == index ? 1 : 0.3)
                }
            }
            .padding(.vertical, 9)
        }
        .accessibilityLabel("回答中")
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(320))
                withAnimation(.easeInOut(duration: 0.25)) { lit = (lit + 1) % 3 }
            }
        }
    }
}
