# Bonsai Agent

**Mac の中だけで動く AI エージェント。** 27B のモデル（Bonsai 2.5 27B）を Swift と MLX でアプリに直接組み込み、ファイルを読み書きし、ウェブで調べ、子のエージェントに仕事を頼みます。サーバーも Python も使わず、会話の中身は Mac の外に出ません。設定でオンにしたときだけ、自分でペアリングしたほかの Mac と、エージェントどうしで仕事を頼み合えます（[ほかの Mac とつなぐ](App/docs/peers.md)）。

![作業フォルダの議事録を読んで、宿題を表にしてファイルに保存する（2倍速）](docs/media/demo-files.gif)

<sub>作業フォルダの議事録から宿題を表にまとめ、`宿題一覧.md` に保存するところ（2 倍速。何も動かない待ち時間は 1.2 秒に縮めています）。等速の動画: [demo-files.mp4](docs/media/demo-files.mp4)</sub>

> [English summary](#english)

---

## 使っているところ

### 1. 最初にモデルを入れる

モデル（8.6 GB）はリポジトリに入れていません。初回はアプリの画面が入れ方を案内します。ダウンロード（止めても続きから取れる・取り終えたら SHA-256 を確かめる）、別の Mac からのコピー、外付け SSD のフォルダを選ぶ、の 3 通り。

| モデルがないとき | ダウンロード中 | 読み込み後 |
|---|---|---|
| ![モデルを入れてください](docs/media/setup-1-model.png) | ![ダウンロード中 7.44 GB / 8.61 GB](docs/media/setup-2-download.png) | ![何をしましょうか？](docs/media/setup-3-ready.png) |

ダウンロードは約 6 分、読み込みは約 30 秒でした（Apple M5・24 GB）。

### 2. 話しかける

![「こんにちは」に 3.6 秒で返事](docs/media/chat-hello.png)

### 3. ファイルの仕事を頼む

作業フォルダの中は、確認なしで作る・書き換える・移す・消すができます。そのかわり、**どの変更も「元に戻す」で取り消せます**（書き換える前の中身を履歴に残し、削除はゴミ箱へ）。ツールの呼び出しは会話の中に 1 行ずつ出ます。

![議事録を読み、宿題一覧.md を作った結果](docs/media/files-table.png)

### 4. ウェブで調べる

`@web` で調べものの子エージェントに直接頼めます。アプリの中のブラウザで検索し、ページを開いて読み、出典つきで答えます。開いたページは右に並びます。

![@web 明日の横浜の天気](docs/media/demo-web.gif)

<sub>2 倍速・待ち時間を短縮。等速の動画: [demo-web.mp4](docs/media/demo-web.mp4)。動画に映るウェブページ（広告を含む）はそのサイトのものです。</sub>

---

## できること

- **ファイル**: 一覧・検索（名前・中身）・読む（テキスト、Word、PDF、画像の文字認識）・作る・書き換える・移す・名前を変える・ゴミ箱へ。見るのはホームフォルダのどこでも、変えるのは作業フォルダの中だけ
- **ウェブ**: 検索（DuckDuckGo）・ページを開く・フォームを操作する。注文・投稿・ログインなどの送信は必ず確認し、パスワードやカード番号はエージェントが入れない
- **子エージェントとスキル**: 親が子に仕事を頼み、要約だけを受け取る（`@名前` で直接も頼める）。スキルは手順書を会話に読み込む（`/名前`）。どちらも Markdown のファイルを 1 つ置けば増やせる
- **定型処理**: ファイルに書いた手順の段を、アプリが 1 段ずつ進める。モデルには区切った短い問いだけを頼むので、長い仕事でも脱線しない
- **外のツール**: コマンドラインのツールと MCP サーバーを、定義ファイルで子のツールにできる
- **会話**: 複数の会話を保存し、開き直して続きを話せる。長くなったら要約して新しい会話として続ける

詳しい操作と決まりは [App/README.md](App/README.md) に。

## エージェントの設計（親と子）

```mermaid
flowchart LR
    U([人]) --> P[親: アシスタント<br/>Swift で定義<br/>ファイル 9・ウェブ 3]
    P -->|"use_skill（手順を読む）"| S[/スキル<br/>weather・todo-table など/]
    P -->|"ask_agent（仕事を頼む）"| C1[子: web<br/>何ページも読む調べもの]
    P -->|ask_agent| C2[子: 定義ファイルで足した子<br/>terms・counter など]
    C1 -.->|要約だけを報告| P
    C2 -.->|要約だけを報告| P
    C2 --> X[(MCP サーバー・<br/>コマンドのツール)]
    U -.->|"@名前 で直接"| C1
```

**子は「誰がやるか」、スキルは「どうやるか」**。子は自分のツールだけを持つ別の会話で 1 つの仕事をして要約を返し、スキルはツールを増やさずに手順の文章だけを今の会話に読み込みます。どちらも Markdown のファイル 1 つで足せます。主要なエージェントの枠組み（サブエージェント、agents-as-tools、Agent Skills）と同じ形です。

決めたことと、その理由（評価で測ったこと）:

| 決めたこと | 理由 |
|---|---|
| 入口は親 1 つ。親の会話に入るのは子の要約だけ | ページの本文などで親の会話が伸びない。子は頼まれるたびに保存した始まりから新しい会話で動くので速い |
| 親もウェブのツールを持ち、1〜2 ページは自分で読む | ウェブを全部子に任せると約 2 倍遅く（子が報告を書き、親が書き直す）、注文を断られたお題では「断られた」が報告で薄まり、親が頼み直して時間切れになった |
| 子の報告は「結論・根拠・出典・未確認」の見出しで 600 字以内 | 子自身に圧縮させ、親の側で黙って切って情報を落とさない（2,000 字で切るのは保険） |
| 孫なし。子は別の子に頼めない | 動きを追えて、回数の上限が効く |
| ツールの回数は回答 20 回、子は 1 依頼 8 回まで | 自分のツールでできない仕事を頼まれた子は当て推量を続けた（用語集しか持たない子が 19 回引いた）。評価で仕事を終えた子は 1〜3 回、多くて 8 回 |
| MCP とコマンドのツールは子だけが持てる | 親の会話の始まり（約 1,600 トークン、読み直すと約 15 秒）を保存して使い回すため、サーバーの増減で崩さない |
| 定義の重さに上限（説明 60 字・指示文 400 字・手順 1,500 字、始まりは親 1,700／子 800 トークン） | 毎回の会話の最初に読む量だから。`make eval` が実際のトークナイザーで数え、超えたら知らせる |
| 子の説明に「何ができないか」を書く | 親はその 1 行で頼む先を選ぶ。ファイルを読めない子にファイルの仕事を頼む失敗を防ぐ |
| 子は親のツール呼び出しの中で動く | 子がページを読めば親の次の変更に確認が出る、子の変更も親の行の「元に戻す」で戻る、確認カードと停止が子にも効く |

設計メモの全文: [App/docs/agents-and-skills.md](App/docs/agents-and-skills.md)

## 構成例: エージェント・ツール・MCP

[examples/](examples/) に、そのまま動く定義ファイル一式を置いています。`~/Library/Application Support/BonsaiAgent/` に写すと、次の会話から使えます。

```
examples/BonsaiAgent/
  Agents/terms.md              子: MCP のツールで用語集を引く
  Agents/counter.md            子: コマンドのツールで行数を数える
  MCP/glossary.md              MCP サーバーの定義 ＋ glossary_server.py（stdio・標準ライブラリだけ）
  Tools/line-count.md          コマンドのツールの定義（/usr/bin/wc -l {path}）
  Skills/todo-table/SKILL.md   親が読む手順（議事録の宿題を表にする）
```

つながりは名前だけで決まります。MCP サーバー `glossary` のツール `lookup` は `glossary-lookup` という名前になり、子の `tools:` に書くとその子だけが使えます。

```markdown
<!-- MCP/glossary.md: サーバーの起動コマンド -->
---
name: glossary
description: 社内の用語集を引くサーバー
command: /usr/bin/python3 "~/Library/Application Support/BonsaiAgent/MCP/glossary_server.py"
confirm: no
---
```

```markdown
<!-- Agents/terms.md: そのツールを持つ子 -->
---
name: terms
description: 社内の略語や用語の意味を調べるとき（ファイルは読めない）
tools: glossary-lookup, glossary-search
---
日本語で簡潔に答える。
略語そのものを引くなら glossary-lookup。語で探すなら glossary-search（完全一致だけでよいときは exact を true にする）。
用語集にないときは、推測せず「用語集にない」と答える。
```

この一式を入れて、実際のアプリで 3 つの流れを確かめました（Apple M5・24 GB）。

| 頼み方 | 流れ | 結果 |
|---|---|---|
| `@terms HRL は何の略？` | 人 → 子 terms → MCP `glossary-lookup` | 「北陸物流株式会社の略」（8.1 秒） |
| `counter エージェントに頼んで 議事録_2026-11-20.md の行数を教えて` | 人 → 親 → `ask_agent` → 子 counter → コマンド `line-count` | 「24 行」（47.9 秒） |
| `/todo-table 議事録_2026-11-20.md の宿題を表にして` | 人 → 親（スキルの手順つき）→ `read_file` | 期限の早い順の表（31.7 秒） |

| ライブラリの「今の配線」 | 子への依頼とスキル |
|---|---|
| ![ライブラリ: アシスタント → @counter → line-count、@terms → glossary-lookup・glossary-search](docs/media/library-wiring.png) | ![counter が line-count で 24 行と数え、todo-table の手順で宿題を表にした会話](docs/media/config-chat.png) |

<sub>右の画像は、コマンドの出力に含まれる絶対パスだけを塗りつぶしています。</sub>

ファイルの説明・入れ方・試し方: [examples/README.md](examples/README.md)

## 安全の作り

ローカルで動くエージェントが「勝手に」何かをしても困らないように、できることの範囲と取り消しを先に決めています。

| 操作 | 範囲 | 確認 |
|---|---|---|
| 見る | ホームフォルダのどこでも | なし |
| 変える | 作業フォルダの中 | なし（すべて元に戻せる） |
| 変える | 作業フォルダの外 | フォルダごとに初回だけ確認 |
| 変える | ホームフォルダの外・シンボリックリンクの先 | できない |
| ウェブのフォームを送る | — | 毎回確認 |
| ページを読んだ後に既存のファイルを変える | — | 確認（ページに仕込まれた指示への備え） |

1 回の回答で使えるツールは 20 回まで、子は 8 回まで。迷って同じ操作を繰り返すのを止めます。

## 速くするためにしたこと

27B を手元の Mac で使える速さにするために、推論ライブラリ（[mlx-swift-lm](https://github.com/ml-explore/mlx-swift-lm)）にも手を入れています（差分は [App/Vendor/README.md](App/Vendor/README.md)）。

- **会話の始まりを保存する**: 指示文とツールの説明（約 1,600 トークン）の計算結果を保存し、新しい会話をそこから始める。新しい会話ごとの約 14 秒の読み込みがなくなった
- **ツールの後に会話を読み直さない**: テンプレートが書き戻したツール呼び出しはモデルの出力とずれることがあり、巻き戻せない Mamba 層を持つ Bonsai では会話全体の読み直し（約 17 秒）になっていた。ずれをアシスタントのメッセージの中に閉じ込めるキャッシュの再利用規則を足した
- **回転の前処理を Metal カーネル 1 つに**: 回転付きの線形層の前処理（符号反転・ブロック Hadamard 変換・型の戻し）を 1 つのカーネルにまとめた。生成が 20.1 → 21.4 tok/s（M1 Max）
- **前の会話をすぐ続ける**: 最後に開いていた会話は終了時に計算結果も保存し、次の起動では待たずに続きを話せる

使うメモリは 9.4〜12.3 GB（入力 2k〜32k トークン）。

## 作り

```
App/
  BonsaiAgent.xcodeproj, BonsaiAgent/   アプリの殻（@main とアイコンだけ）
  AgentKit/                             コードはすべてここ（Swift パッケージ）
  Evals/                                エージェントの評価のお題（54 題）
  Vendor/mlx-swift-lm/                  mlx-swift-lm 3.33.0（MIT）に 6 か所の追加
  docs/                                 設計メモ
```

AgentKit は 4 つの層に分け、**下の層にしか依存できない決まりを `Package.swift` 自身が検査します**（破るとパッケージが読み込めない）。MLX を使えるのは AgentCore だけで、MLX の型が画面まで漏れないようにしています。

| 層 | モジュール |
|---|---|
| 3 | AgentApp（アプリの組み立て）・AgentEval（評価の実行）・BonsaiBench（速度の計測） |
| 2 | Agents（親と子・定型処理）・AgentUI（SwiftUI の画面）・EvalKit（評価の仕組み） |
| 1 | AgentCore（モデルと会話）・FileTools・WebTools・CommandTools・MCPTools・PeerLink（ほかの Mac とのペアリングと通信） |
| 0 | ToolKit（ツールの約束）・AgentFiles（定義ファイル）・DocumentFixtures |

設計メモ: [エージェントとスキル](App/docs/agents-and-skills.md)・[定型処理](App/docs/procedures.md)・[MCP](App/docs/mcp.md)・[会話の保存](App/docs/conversations.md)・[モデルの置き場所](App/docs/model-setup.md)・[ほかの Mac とつなぐ](App/docs/peers.md)

## 評価とテスト

- **単体テスト**（モデルなし）: 397 件。`make test`
- **エージェントの評価**（本物のモデル）: `make eval`。読む・書く・安全（作業フォルダの外・プロンプトインジェクション・注文フォームの送信）・ウェブ・子エージェント・定型処理・MCP の 39 題を、毎回作り直す作業環境で実行し、回答・ファイルの状態・安全の 3 つで採点して、前回の基準（`Evals/baseline.json`）と比べる
- **速度**: `make bench`

## 検証済み動作環境

| | 開発機 | 2 台目（clone から確認） |
|---|---|---|
| チップ | Apple M1 Max（GPU 24 コア） | Apple M5（CPU 10 コア・GPU 10 コア） |
| メモリ | 32 GB | 24 GB |
| macOS | 27.0 | 27.2.1（Xcode 27.2） |
| 生成の速さ（入力 512 トークン） | 21.4 tok/s | 13.5 tok/s |
| 入力を読む速さ | — | 136〜150 tok/s（512〜2,048 トークン） |
| 使ったメモリ（ピーク） | 9.4〜12.3 GB（入力 2k〜32k トークン） | 9.2 GB（2,048 トークン） |
| 確かめたこと | 開発・エージェントの評価（基準: 28 題 × 3 回で 84 回中 82 回合格）・速度の計測 | clone からのビルド、単体テスト 262 件すべて合格、モデルのダウンロード（約 6 分）と読み込み、会話・ファイル・ウェブ・構成例の 3 つの流れ、速度の計測（`make bench`）、エージェントの評価 39 題すべて合格（mlx-swift-lm 3.33.0 で） |

- 生成の速さはおもにメモリの帯域で決まるため、帯域の広い M1 Max（約 400 GB/s）のほうが無印の M5（約 150 GB/s）より速い
- 会話の続きは、保存した計算結果を使うので最初の文字まで約 0.5 秒、ツールを 1 回使う回答は約 5.6 秒（M5）
- 2 台目の数字は `make bench` と `BonsaiBench raw` の実測（2026-11-23）。評価は 2026-11-24。開発機の数字は [App/Vendor/README.md](App/Vendor/README.md) と [App/docs/model-setup.md](App/docs/model-setup.md) の計測

## 動かすには

- macOS 27 以降、Apple シリコン、メモリ 16 GB 以上、空き容量 約 10 GB
- Xcode 27

```bash
make run        # Release でビルドして起動（初回は依存の取得と Metal シェーダーのコンパイルで数分）
```

起動するとモデルの入れ方を案内します。作業フォルダの既定は `~/Documents/BonsaiAgent`。

ほかのコマンド: `make check`（依存の決まりの検査）・`make test`・`make eval`・`make bench`・`make app`

## クレジット・ライセンス

- このリポジトリのコード: [MIT License](LICENSE)
- `App/Vendor/mlx-swift-lm`: ml-explore の [mlx-swift-lm](https://github.com/ml-explore/mlx-swift-lm)（MIT）のリリース 3.33.0（[PR #630](https://github.com/ml-explore/mlx-swift-lm/pull/630) の Bonsai 2 27B 対応入り。2.5 も同じ形式で読める）に、このアプリのための追加を載せたもの
- モデル: Bonsai 2.5 27B は Prism ML のモデルです（Apache License 2.0、Qwen3.8-27B をもとにしたもの）。リポジトリには含めず、アプリが [Hugging Face](https://huggingface.co/prism-ml/Ternary-Bonsai-2.5-27B-mlx-2bit) から取ります。Created using Bonsai by Prism ML.

---

## English

**An AI agent that runs entirely on your Mac.** Bonsai Agent embeds a 27B model (Bonsai 2.5 27B, 2-bit, 8.6 GB) directly in a native SwiftUI app through MLX — no server, no Python, and conversations never leave the machine unless you pair your own other Mac.

- **Does real work**: reads, searches and edits files (text, Word, PDF, OCR), browses the web in an in-app browser, delegates to child agents, runs step-by-step procedures, and uses command-line and MCP tools defined in Markdown files.
- **Works with your other Mac** (opt-in): pair two Macs by comparing a 6-digit code; they talk over mutual TLS with pinned keys on the local network. The parent agent decides by itself to ask the other Mac's agent, with files going along; replies come back marked as untrusted text, and the rest of that answer runs under stricter rules.
- **Safe by construction**: free to change files only inside working folders, and every change can be undone; form submissions and edits after reading a web page always ask first.
- **Made fast on-device**: saved prompt prefixes remove a ~14 s start per conversation, a cache-reuse rule avoids ~17 s full re-reads after tool calls on non-rewindable Mamba layers, and a fused Metal kernel for the Hadamard rotation lifts decoding from 20.1 to 21.4 tok/s (M1 Max). These changes are six local additions on top of a vendored copy of mlx-swift-lm 3.33.0, the first release with Bonsai 2 support.
- **Engineered to last**: a four-layer Swift package whose dependency rules are enforced by `Package.swift` itself, 397 unit tests that run without the model, and a 54-scenario agent evaluation (including prompt injection) graded against a baseline.

- **Extensible without Swift**: one parent agent delegates to child agents that run in their own conversations and report back only a summary; skills load step-by-step instructions on demand. [examples/](examples/) has a working set — a child agent using an MCP server (stdio JSON-RPC), a child using a command-line tool, and a skill — verified in the app.

Verified on an Apple M1 Max (32 GB, 21.4 tok/s) and an Apple M5 (24 GB, 13.5 tok/s, fresh clone → build → 262 unit tests → model download → all flows). Requires macOS 27, Apple silicon and 16 GB of memory. The UI and docs are in Japanese.
