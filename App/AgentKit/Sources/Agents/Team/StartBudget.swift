/// How many tokens an agent's conversation may start with: its instructions and tool descriptions
/// as the model reads them (the chat template's own part included). Every start is computed once
/// and saved (see Prelude), but it is still read the first time, takes memory, and more tools make
/// the choice harder for the model. `make eval` measures every agent and warns when one is over.
///
/// Measured 2026-11-25 (`make eval` prints the first three): the parent 1,655 (9 file tools, 3 web
/// tools, use_skill, ask_agent), the parent with one paired Mac 1,712 ("MacBook Air"), with two
/// 1,717 ("MacBook Air" and "Studio"), the web agent 755 (3 web tools, create_file, use_skill). About
/// 300 of each are the template's own text.
/// The parent's budget is 1,720 (it was 1,700) to fit two paired Macs: each Mac's handle in
/// ask_agent's menu (5 to 8 tokens) and the menu's last line, shared by the Macs, on what they are
/// for and on sending this Mac's files (49, MacMenu.sharedLine), read only when a Mac is paired.
/// Without the words on files the file went along 4 times in 6 in the evals (`peer.ask-with-file`),
/// with them 8 in 8; like words in the task's description did worse (2 in 8). A line of its own for
/// each Mac (23 tokens) took two Macs over. Part of the room came from the instruction line on
/// another Mac's replies, dropped (19 tokens, no effect in the evals). A third Mac goes over, which is
/// accepted: a person pairs few Macs, and `make eval` measures the start with one.
public enum StartBudget {
    static let parentTokens = 1_720
    static let childTokens = 800

    /// The parent is the first of `Assistant.setupsForInspection`, and `Assistant.parentForInspection` with Macs.
    public static func tokens(isParent: Bool) -> Int {
        isParent ? parentTokens : childTokens
    }
}
