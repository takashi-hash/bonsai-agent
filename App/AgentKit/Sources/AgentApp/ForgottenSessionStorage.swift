import AgentUI
import Foundation

/// Keeps the forgotten sessions between launches (in the app's preferences): requests whose
/// conversation was removed while the other Mac might still answer (ForgottenSessions).
enum ForgottenSessionStorage {
    static let key = "forgottenSessions"

    static func load() -> [ForgottenSession] {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode([ForgottenSession].self, from: $0) } ?? []
    }

    static func save(_ sessions: [ForgottenSession]) {
        UserDefaults.standard.set(sessions.isEmpty ? nil : try? JSONEncoder().encode(sessions), forKey: key)
    }
}
