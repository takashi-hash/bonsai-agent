import AgentFiles

/// How the ライブラリ window shows each kind of definition, in one place: its word and its symbol
/// (the list's rows, the top of its details), what a definition of the kind does, and the words
/// of the button that opens its folder and of the form that makes a new one.
extension DefinitionKind {
    /// "エージェント", "スキル", "定型処理", "ツール", "MCP サーバー"
    var label: String {
        switch self {
        case .agent: "エージェント"
        case .skill: "スキル"
        case .procedure: "定型処理"
        case .tool: "ツール"
        case .server: "MCP サーバー"
        }
    }

    /// The symbol beside a definition of this kind.
    var symbol: String {
        switch self {
        case .agent: "person.crop.circle"
        case .skill: "book"
        case .procedure: "list.bullet.rectangle"
        case .tool: "terminal"
        case .server: "server.rack"
        }
    }

    /// What a definition of this kind does, at the top of its details.
    var meaning: String {
        switch self {
        case .agent: "頼むと、別の会話で自分のツールを使って仕事をし、報告を返す"
        case .skill: "当てはまる仕事のとき、手順として会話に読み込まれる"
        case .procedure: "決まった手順をアプリが順に進める。モデルに頼むのは短い部分だけ"
        case .tool: "決まったコマンドを実行する。子のエージェントの tools に名前を書くと使える"
        case .server: "起動するとツールの一覧を返す。子の tools にそのツールの名前を書くと使える"
        }
    }

    /// The button at the end of the kind's section that opens its folder in Finder.
    var folderButtonTitle: String {
        switch self {
        case .agent: "エージェントのフォルダを開く…"
        case .skill: "スキルのフォルダを開く…"
        case .procedure: "定型処理のフォルダを開く…"
        case .tool: "ツールのフォルダを開く…"
        case .server: "MCP のフォルダを開く…"
        }
    }

    /// The folder button's help: which folder, with a file's place in it.
    var folderHelp: String {
        switch self {
        case .agent: "自分のエージェントを置くフォルダ（Agents/<名前>.md）を Finder で開く。新しい会話から使われる"
        case .skill: "自分のスキルを置くフォルダ（Skills/<名前>/SKILL.md）を Finder で開く。新しい会話から使われる"
        case .procedure: "自分の定型処理を置くフォルダ（Procedures/<名前>.md）を Finder で開く。新しい会話から使われる"
        case .tool: "自分のツールを置くフォルダ（Tools/<名前>.md）を Finder で開く。新しい会話から使われる"
        case .server: "自分の MCP サーバーを置くフォルダ（MCP/<名前>.md）を Finder で開く。新しい会話から使われる"
        }
    }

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
}
