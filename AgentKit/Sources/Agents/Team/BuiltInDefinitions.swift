import Foundation

/// The agents, skills and procedures that come with the app (Sources/Agents/BuiltIn). Same layout as the
/// person's folder, so one can be copied there and changed; the person's copy then replaces it.
public enum BuiltInDefinitions {
    public static var folder: URL {
        Bundle.module.url(forResource: "BuiltIn", withExtension: nil)!
    }
}
