import AgentFiles

/// What the new-procedure form says for each kind of step: an example of what goes after the
/// colon, shown in the empty field, and what the field takes, under it.
extension ProcedureStep.Kind {
    var placeholder: String {
        switch self {
        case .collect: "{folder}/*.md"
        case .askEachFile: "要点を 3 行で"
        case .combine: "一つの報告にまとめる。見出しは「要点」と「詳細」"
        case .askAgent: "各項目の最新の情報を調べる"
        case .write: "報告-{年月}.md"
        case .check: "要点, 詳細"
        case .verify: "数字が入力の文書と同じ"
        }
    }

    var hint: String {
        switch self {
        case .collect: "集めるファイルのパターン。* は最後の部分だけ"
        case .askEachFile: "集めたファイルを 1 つずつ読ませて頼む文"
        case .combine: "ここまでの文を渡して頼む文"
        case .askAgent: "子に頼む文。ここまでの文も渡す"
        case .write: "直前の文を書き出す先。.docx なら Word"
        case .check: "書いたファイルにあるべき語。カンマで区切る"
        case .verify: "モデルに確かめさせる要件"
        }
    }
}
