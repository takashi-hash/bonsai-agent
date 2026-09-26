import Foundation

/// A message the person addressed by name: "@web 明日の横浜の天気" goes to that child agent,
/// "/weather 明日の横浜" goes to the parent with that skill's steps in front of it. Anything else
/// goes to the parent as it is (so does a name nobody has; TeamConversation checks the names).
enum DirectCall: Equatable {
    case agent(String, task: String)
    /// A skill alone can be a whole request ("/weekly-report"), so its task may be empty.
    case skill(String, task: String)

    init?(_ message: String) {
        guard let mark = message.first, mark == "@" || mark == "/" else { return nil }
        let name = message.dropFirst().prefix { !$0.isWhitespace }
        let task = message.dropFirst(1 + name.count).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        if mark == "@" {
            guard !task.isEmpty else { return nil }
            self = .agent(String(name), task: task)
        } else {
            self = .skill(String(name), task: task)
        }
    }
}
