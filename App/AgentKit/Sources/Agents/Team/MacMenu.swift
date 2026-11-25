import ToolKit

/// The paired Macs as ask_agent's description offers them after the children: one line per Mac
/// askable when the conversation started, by its handle alone ("- mac:Studio"), then one line shared
/// by all of them on what a Mac is for and how this Mac's files go along. The parent reads it at the
/// start of every conversation with Macs (its prelude is made with them, so a change in the pairings
/// makes a new one: PreludeKey covers the tool descriptions), so a further Mac adds only its handle.
/// A value of the Macs alone, so the parent can be read with Macs for measuring its start
/// (`Assistant.parentForInspection`) without anything that asks them.
struct MacMenu {
    /// The Macs it lists: those askable when the conversation started.
    let listed: [AskableMac]

    /// The line after the Macs. It says what they are for, once (a line of its own for each Mac cost
    /// 23 tokens, so two Macs went over StartBudget), and how to name this Mac's files so they go
    /// along (TaskFiles finds no path run into other words, "見積.txtを"): the model read the file and
    /// pasted its text into the task instead, and wrote the path into other words; in the evals
    /// (`peer.ask-with-file`) the file went 4 times in 6 without the words on files, 2 in 8 with like
    /// words in the task's description instead, and 8 in 8 with them in this place. Last, no path to
    /// write to here: the task's description asks for one, which suits a child on this Mac, but it
    /// means nothing on the other Mac, and an existing file it names would go along.
    static let sharedLine =
        "mac: はほかの Mac のエージェント。その Mac にあるファイルを使うとき。こちらのファイルは中身を写さず task にパスを「」で囲んで書く（ファイルが送られる）。こちらの書き出す先は書かない"

    /// The lines after the children's; none without a Mac, so a start without Macs reads no word of them.
    var lines: [String] {
        listed.isEmpty ? [] : listed.map { "- \($0.handle)" } + [Self.sharedLine]
    }

    /// The Mac `name` means among the Macs askable now (MacNames); nil when it means none of them.
    /// - Throws: MacAskingError.notAskable for one this menu offered that cannot be asked now.
    func find(_ name: String, among now: [AskableMac]) throws -> AskableMac? {
        if let mac = MacNames.find(name, among: now) { return mac }
        if let gone = MacNames.find(name, among: listed) { throw MacAskingError.notAskable(gone.handle) }
        return nil
    }
}
