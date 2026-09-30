/// How many tokens an agent's conversation may start with: its instructions and tool descriptions
/// as the model reads them (the chat template's own part included). Every start is computed once
/// and saved (see Prelude), but it is still read the first time, takes memory, and more tools make
/// the choice harder for the model. `make eval` measures every agent and warns when one is over.
///
/// Measured 2026-09-30 (`make eval` prints them): the parent 1,655 (9 file tools, 3 web tools,
/// use_skill, ask_agent), the web agent 755 (3 web tools, create_file, use_skill). About 300 of
/// each are the template's own text.
public enum StartBudget {
    static let parentTokens = 1_700
    static let childTokens = 800

    /// The parent is the first of `Assistant.setupsForInspection`.
    public static func tokens(isParent: Bool) -> Int {
        isParent ? parentTokens : childTokens
    }
}
