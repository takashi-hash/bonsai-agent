/// How many tokens an agent's conversation may start with: its instructions and tool descriptions
/// as the model reads them (the chat template's own part included). Every start is computed once
/// and saved (see Prelude), but it is still read the first time, takes memory, and more tools make
/// the choice harder for the model. `make eval` measures every agent and warns when one is over.
///
/// Measured 2026-11-25 (`make eval` prints them): the parent 1,655 (9 file tools, 3 web tools,
/// use_skill, ask_agent), the parent with one paired Mac 1,710, the web agent 755 (3 web tools,
/// create_file, use_skill). About 300 of each are the template's own text.
/// The parent's budget is 1,720 (it was 1,700) to fit one paired Mac: its line in ask_agent's menu
/// (23 tokens) and the menu's last line on sending this Mac's files (32, MacAsk.filesNote), both
/// read only when a Mac is paired. Without that line the file went along 4 times in 6 in the evals
/// (`peer.ask-with-file`), with it 8 in 8; like words in the task's description did worse (2 in 8).
/// Part of the room came from the instruction line on another Mac's replies, dropped (19 tokens, no
/// effect in the evals). Each further Mac adds about 23 and goes over, which is accepted: a person
/// pairs few Macs, and `make eval` measures the start with one.
public enum StartBudget {
    static let parentTokens = 1_720
    static let childTokens = 800

    /// The parent is the first of `Assistant.setupsForInspection`, and `Assistant.parentForInspection` with Macs.
    public static func tokens(isParent: Bool) -> Int {
        isParent ? parentTokens : childTokens
    }
}
