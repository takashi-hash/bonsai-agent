import AgentCore

/// Keeps the histories conversations were started from.
actor StartedHistories {
    private(set) var all: [[HistoryEntry]] = []

    func add(_ history: [HistoryEntry]) {
        all.append(history)
    }
}
