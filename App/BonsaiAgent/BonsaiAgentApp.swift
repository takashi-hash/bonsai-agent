import AgentApp
import SwiftUI

// The app is a shell: everything lives in AgentKit (see README.md at the repository root).
@main
struct BonsaiAgentApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        AgentAppScene()
    }
}
