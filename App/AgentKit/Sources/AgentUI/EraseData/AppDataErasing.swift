public import Foundation

/// Lists and removes the app's data by scope (the app knows where it all is: docs/uninstall.md 2.).
@MainActor
public protocol AppDataErasing {
    /// What `erase(scope)` would remove, each with its size; only what is there.
    func items(in scope: DataScope) -> [DataItem]
    /// Removes it. The app quits afterwards, so nothing open points at what is gone.
    func erase(_ scope: DataScope) async throws -> ErasureResult
    /// The folder of the person's definitions, to copy what they want to keep before "すべて".
    var definitionsFolder: URL { get }
    /// Every place the app keeps something, for the help on removing it by hand.
    var locations: [URL] { get }
}
