/// Waiting a limited time for something to come: the agent's answer from another Mac (AgentUI's
/// AgentAsking), Bonjour's first list of the Macs nearby (PeerLink's PeerDialer).
extension AsyncSequence where Self: Sendable, Element: Sendable {
    /// The first element `isWanted` takes, or nil when none comes within `limit` (the sequence ended
    /// or failed first, or the time ran out). The sequence is not read any further either way.
    public func first(within limit: Duration, where isWanted: @escaping @Sendable (Element) -> Bool = { _ in true }) async -> Element? {
        await withTaskGroup(of: Element?.self) { group in
            group.addTask {
                do {
                    for try await element in self where isWanted(element) { return element }
                } catch {}
                return nil
            }
            group.addTask {
                try? await Task.sleep(for: limit)
                return nil
            }
            defer { group.cancelAll() }
            return await group.next() ?? nil
        }
    }
}
