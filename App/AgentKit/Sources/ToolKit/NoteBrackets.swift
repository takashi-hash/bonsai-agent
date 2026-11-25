/// The app marks what it tells the model with 「［…］」 notes (the date, the working folders, a
/// child's report and what the person refused, an undo, a procedure that ran). Text nobody vetted
/// that is put in front of the model (a web page, a search result, an MCP server's or a command's
/// output, a child's answer that may repeat a page) has its ［ and ］ turned into 〔 and 〕, so it
/// cannot close the note it is in or write a line that passes for one of the app's. One character
/// for one (also when a mark is put on one), so counts and offsets in the text stay as they were.
public enum NoteBrackets {
    public static func escaped(_ text: String) -> String {
        var scalars = String.UnicodeScalarView()
        scalars.append(
            contentsOf: text.unicodeScalars.map { scalar in
                switch scalar {
                case "［": "〔"
                case "］": "〕"
                default: scalar
                }
            })
        return String(scalars)
    }
}
