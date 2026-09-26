import AgentFiles
import Foundation

/// Keeps which agents and skills the person marked for the parent's lists (in the app's preferences).
enum ListingStorage {
    static let agentsKey = "listedAgents"
    static let skillsKey = "listedSkills"

    /// The marked names, or nil while the person has not marked any (the first by name are listed then).
    static func load() -> Listing? {
        let defaults = UserDefaults.standard
        guard let agents = defaults.stringArray(forKey: agentsKey), let skills = defaults.stringArray(forKey: skillsKey) else {
            return nil
        }
        return Listing(agents: Set(agents), skills: Set(skills))
    }

    static func save(_ listing: Listing) {
        UserDefaults.standard.set(listing.agents.sorted(), forKey: agentsKey)
        UserDefaults.standard.set(listing.skills.sorted(), forKey: skillsKey)
    }
}
