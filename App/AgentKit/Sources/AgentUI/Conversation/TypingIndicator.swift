import SwiftUI

/// Three dots that pulse in turn where the answer will appear, while the model is thinking or a
/// tool is running. During a long read they are followed by how far it has come.
struct TypingIndicator: View {
    var reading: ReadingProgress?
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
            if let reading {
                HStack(spacing: 8) {
                    ProgressView(value: reading.fraction).frame(width: 120)
                    Text(reading.label).font(.callout).foregroundStyle(.secondary).monospacedDigit()
                }
                .padding(.top, 3)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(reading?.label ?? "回答中")
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(320))
                withAnimation(.easeInOut(duration: 0.25)) { lit = (lit + 1) % 3 }
            }
        }
    }
}
