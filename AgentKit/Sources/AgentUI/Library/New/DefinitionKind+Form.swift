import AgentFiles

/// What the "new definition" form says for each kind, in one place: its title, and the words of
/// the two fields every kind has — an example name and what the name is for, an example
/// description and what the description says. (The words of a kind's own fields are in its form.)
extension DefinitionKind {
    /// The title of the form that makes a new definition of this kind.
    var formTitle: String {
        switch self {
        case .agent: "新しいエージェント"
        case .skill: "新しいスキル"
        case .procedure: "新しい定型処理"
        case .tool: "新しいツール"
        case .server: "新しい MCP サーバー"
        }
    }

    /// An example name, shown in the empty field.
    var nameExample: String {
        switch self {
        case .agent: "terms"
        case .skill: "weather"
        case .procedure: "monthly-report"
        case .tool: "line-count"
        case .server: "glossary"
        }
    }

    /// What the name is for, said after the rule every name follows.
    var nameUse: String {
        switch self {
        case .agent: "@名前 で頼む"
        case .skill: "/名前 で使う"
        case .procedure: "/名前 で実行する"
        case .tool: "子の tools に書く名前"
        case .server: "ツール名の前に付く（名前-ツール）"
        }
    }

    /// An example description, shown in the empty field.
    var descriptionExample: String {
        switch self {
        case .agent: "略語や用語を調べるとき"
        case .skill: "天気・気温・降水確率を調べるとき"
        case .procedure: "reports の各ファイルを要約して報告書を作る"
        case .tool: "ファイルの行数を数える"
        case .server: "社内の用語集を引くサーバー"
        }
    }

    /// What the description says, and where its one line is read.
    var descriptionHint: String {
        switch self {
        case .agent: "いつ頼むか。親の一覧の 1 行"
        case .skill: "いつ読むか。親の一覧の 1 行"
        case .procedure: "何を作るか。ライブラリの 1 行"
        case .tool: "何をするか。モデルが読む 1 行"
        case .server: "何を提供するか。ライブラリと確認カードの 1 行"
        }
    }
}
