# 構成例: 親エージェント・子エージェント・ツール・MCP・スキル

Swift を書かずに、Markdown のファイルだけでエージェントの仕事を増やす例です。`BonsaiAgent/` の中身を `~/Library/Application Support/BonsaiAgent/` に写すと、次の会話から使えます。

```mermaid
flowchart LR
    U([人]) -->|話しかける| P[親: アシスタント<br/>ファイル 9・ウェブ 3]
    U -.->|"@terms で直接"| T
    P -->|use_skill| S[/スキル todo-table<br/>read_file・create_file/]
    P -->|ask_agent| T[子: terms]
    P -->|ask_agent| C[子: counter]
    T -->|glossary-lookup<br/>glossary-search| M[(MCP サーバー glossary<br/>stdio・JSON-RPC)]
    C -->|line-count| W["コマンド<br/>/usr/bin/wc -l"]
```

## ファイル

```
BonsaiAgent/
  Agents/terms.md              子: MCP のツールで用語集を引く
  Agents/counter.md            子: コマンドのツールで行数を数える
  MCP/glossary.md              MCP サーバーの定義（起動コマンド）
  MCP/glossary_server.py       サーバー本体（stdio。Python の標準ライブラリだけ）
  Tools/line-count.md          コマンドのツールの定義
  Skills/todo-table/SKILL.md   親が読む手順（議事録の宿題を表にする）
```

### 子エージェント × MCP

```markdown
<!-- Agents/terms.md -->
---
name: terms
description: 社内の略語や用語の意味を調べるとき（ファイルは読めない）
tools: glossary-lookup, glossary-search
---
日本語で簡潔に答える。
略語そのものを引くなら glossary-lookup。語で探すなら glossary-search（…）。
```

```markdown
<!-- MCP/glossary.md -->
---
name: glossary
description: 社内の用語集を引くサーバー
command: /usr/bin/python3 "~/Library/Application Support/BonsaiAgent/MCP/glossary_server.py"
confirm: no
---
```

- アプリは会話の始まりにサーバーを起動し（`initialize` → `tools/list`）、ツールに `<サーバー名>-<ツール名>` の名前を付けます。サーバー `glossary` のツール `lookup` は `glossary-lookup`
- 子は `tools:` にその名前を書いたものだけを持ちます。引数はサーバーのスキーマの型のまま渡ります（`search` の `exact` は真偽値、`limit` は整数）
- 鍵や接続先が要るサーバーは `env:` に書きます（コマンド行には出さない）

### 子エージェント × コマンド

```markdown
<!-- Tools/line-count.md -->
---
name: line-count
description: ファイルの行数を数える
command: /usr/bin/wc -l {path}
parameters:
  path: 数えるファイルのパス（作業フォルダからの相対か ~/ から）
confirm: no
timeout: 30
---
```

```markdown
<!-- Agents/counter.md -->
---
name: counter
description: ファイルの行数を数えるとき
tools: line-count
---
日本語で簡潔に答える。行数は line-count で数え、数えたファイルと行数を答える。
```

- `{path}` がモデルの渡した値に置き換わります。シェルは通さないので、値に `;` や `|` があってもコマンドにはなりません
- 書き換えるコマンドは `confirm` を消して（既定は確認あり）、実行の前に人が確かめるようにします

### 親 × スキル

```markdown
<!-- Skills/todo-table/SKILL.md -->
---
name: todo-table
description: 議事録の宿題を担当・内容・期限の表にするとき
tools: read_file, create_file
---
1. read_file で議事録を読む（stop を 4000 にして 1 回で読む）。
2. 「宿題」「TODO」「担当」などの見出しから、担当・内容・期限を 1 件ずつ抜き出す。…
3. 期限の早い順に並べ、「| 担当 | 内容 | 期限 |」の表にする。
4. 保存先を言われていれば create_file で書く。…
```

- スキルはツールを増やさず、手順の文章を今の会話に読み込みます。`tools:` のツールを全部持つエージェント（ここでは親）だけが読めます

## 入れ方と試し方

```bash
cp -R examples/BonsaiAgent/ ~/Library/Application\ Support/BonsaiAgent/
```

アプリで新しい会話を始め（⌘N）、次のように頼みます。

| 頼み方 | 流れ |
|---|---|
| `@terms HRL は何の略？` | 人 → 子 terms → MCP `glossary-lookup` |
| `counter エージェントに頼んで 議事録.md の行数を教えて` | 人 → 親 → `ask_agent` → 子 counter → コマンド `line-count` |
| `/todo-table 議事録.md の宿題を表にして` | 人 → 親（スキルの手順つき）→ `read_file` |

3 つとも実際のアプリで動くことを確かめています（結果と画面は [README の「構成例」](../README.md#構成例-エージェントツールmcp)）。定義が読み込めたか・誰が何を持っているかは、ライブラリ（⌘L）の「今の配線」で見られます。書き間違いのあるファイルは読み込まず、理由がライブラリに出ます。

## 決まり（抜粋）

| 項目 | 決まり |
|---|---|
| `name` | 英小文字・数字・`-` で 32 文字まで |
| `description` | 60 文字まで。親の一覧に 1 行で出るので「いつ頼むか」と「何ができないか」を書く |
| エージェントの指示文 | 400 文字まで |
| スキルの手順 | 1,500 文字まで。長い決まりは作業フォルダの `rules/` に置き、手順の中で `read_file` させる |
| MCP・コマンドのツール | 子だけが持てる（親の会話の始まりを保存して使い回すため、サーバーの増減で崩さない） |
| 子 | 別の子には頼めない（孫なし）。1 回の依頼で使えるツールは 8 回まで |

全部の決まりと理由は [App/docs/agents-and-skills.md](../App/docs/agents-and-skills.md)・[App/docs/mcp.md](../App/docs/mcp.md) に。
