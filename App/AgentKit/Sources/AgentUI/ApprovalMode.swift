/// How the person chose to be asked before the agent does what a card asks about (the settings'
/// 「確認」 tab), so the work need not stop at every card. ApprovalCenter reads it at each card and
/// decides by its table; no tool reads it. Kept in the preferences by its raw value, which stays the
/// same once the app has shipped.
public enum ApprovalMode: String, CaseIterable, Identifiable, Sendable {
    /// Every card waits for the person: the default, as before the choice existed.
    case askEachTime
    /// What can be taken back goes ahead without asking; the rest still waits for the person.
    case approveReversible
    /// Nothing waits for the person.
    case approveEverything

    /// Where the person's choice is kept.
    public static let key = "approvalMode"

    public var id: String { rawValue }

    var title: String {
        switch self {
        case .askEachTime: "毎回聞く"
        case .approveReversible: "元に戻せるものは自動"
        case .approveEverything: "すべて自動"
        }
    }

    /// One line, under the choice.
    var detail: String {
        switch self {
        case .askEachTime: "確認カードを出して、あなたが答えるまで待ちます。"
        case .approveReversible: "ファイルの変更とほかの Mac への依頼だけ、聞かずに進めます。"
        case .approveEverything: "どの確認カードも出さずに進めます。"
        }
    }
}
