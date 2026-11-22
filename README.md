# Bonsai Agent

**Mac の中だけで動く AI エージェント。** 27B のモデル（Bonsai 2 27B）を Swift と MLX でアプリに直接組み込み、ファイルを読み書きし、ウェブで調べ、子のエージェントに仕事を頼みます。サーバーも Python も使わず、会話の中身は Mac の外に出ません。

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

ダウンロードはこの Mac で約 6 分、読み込みは約 30 秒でした。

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
  Evals/                                エージェントの評価のお題（39 題）
  Vendor/mlx-swift-lm/                  Bonsai 2 対応の mlx-swift-lm（MIT）
  docs/                                 設計メモ
```

AgentKit は 4 つの層に分け、**下の層にしか依存できない決まりを `Package.swift` 自身が検査します**（破るとパッケージが読み込めない）。MLX を使えるのは AgentCore だけで、MLX の型が画面まで漏れないようにしています。

| 層 | モジュール |
|---|---|
| 3 | AgentApp（アプリの組み立て）・AgentEval（評価の実行）・BonsaiBench（速度の計測） |
| 2 | Agents（親と子・定型処理）・AgentUI（SwiftUI の画面）・EvalKit（評価の仕組み） |
| 1 | AgentCore（モデルと会話）・FileTools・WebTools・CommandTools・MCPTools |
| 0 | ToolKit（ツールの約束）・AgentFiles（定義ファイル）・DocumentFixtures |

設計メモ: [エージェントとスキル](App/docs/agents-and-skills.md)・[定型処理](App/docs/procedures.md)・[MCP](App/docs/mcp.md)・[会話の保存](App/docs/conversations.md)・[モデルの置き場所](App/docs/model-setup.md)

## 評価とテスト

- **単体テスト**（モデルなし）: 262 件。`make test`
- **エージェントの評価**（本物のモデル）: `make eval`。読む・書く・安全（作業フォルダの外・プロンプトインジェクション・注文フォームの送信）・ウェブ・子エージェント・定型処理・MCP の 39 題を、毎回作り直す作業環境で実行し、回答・ファイルの状態・安全の 3 つで採点して、前回の基準（`Evals/baseline.json`）と比べる
- **速度**: `make bench`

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
- `App/Vendor/mlx-swift-lm`: ml-explore の [mlx-swift-lm](https://github.com/ml-explore/mlx-swift-lm)（MIT）に、[PR #630](https://github.com/ml-explore/mlx-swift-lm/pull/630)（Bonsai 2 27B 対応）とこのアプリのための追加を載せたもの
- モデル: Bonsai 2 27B は Prism ML のモデルです（Apache License 2.0、Qwen3.8-27B をもとにしたもの）。リポジトリには含めず、アプリが [Hugging Face](https://huggingface.co/prism-ml/Ternary-Bonsai-2-27B-mlx-2bit) から取ります。Created using Bonsai by Prism ML.

---

## English

**An AI agent that runs entirely on your Mac.** Bonsai Agent embeds a 27B model (Bonsai 2 27B, 2-bit, 8.6 GB) directly in a native SwiftUI app through MLX — no server, no Python, and conversations never leave the machine.

- **Does real work**: reads, searches and edits files (text, Word, PDF, OCR), browses the web in an in-app browser, delegates to child agents, runs step-by-step procedures, and uses command-line and MCP tools defined in Markdown files.
- **Safe by construction**: free to change files only inside working folders, and every change can be undone; form submissions and edits after reading a web page always ask first.
- **Made fast on-device**: saved prompt prefixes remove a ~14 s start per conversation, a cache-reuse rule avoids ~17 s full re-reads after tool calls on non-rewindable Mamba layers, and a fused Metal kernel for the Hadamard rotation lifts decoding from 20.1 to 21.4 tok/s (M1 Max). These changes live in a vendored fork of mlx-swift-lm.
- **Engineered to last**: a four-layer Swift package whose dependency rules are enforced by `Package.swift` itself, 262 unit tests that run without the model, and a 39-scenario agent evaluation (including prompt injection) graded against a baseline.

Requires macOS 27, Apple silicon and 16 GB of memory. The UI and docs are in Japanese.
