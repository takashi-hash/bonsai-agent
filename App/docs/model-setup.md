# モデルの置き場所と入れ方（設計メモ）

アプリが使うモデル（Bonsai 2 27B、約 8.6 GB）を、どこに、どんな形で置けば使えるのか。ないときに、どこにどうやって入れるかをどう伝えるか。ほかの Mac にどう持っていくか。実装に合わせて保つ。

## 1. 置き場所

標準は **`~/Library/Application Support/BonsaiAgent/Models/Ternary-Bonsai-2-27B-mlx-2bit/`**。

- アプリが管理し、消えては困るデータは `Application Support/<アプリ名>/` に置く（Apple の決まり）。`Caches` は OS が消すことがあるので、時間をかけて取ってきた 8.6 GB には向かない
- 会話・定義・変更履歴はすでに `Application Support/BonsaiAgent/`（ライブラリのフォルダ）にある。モデルも同じところの `Models/` に置けば、アプリのデータが 1 か所にまとまり、消すときも運ぶときもそのフォルダだけを見ればよい
- ほかのアプリも、アプリ専用のフォルダの中に `models` を持ち、設定で変えられるようにしている（LM Studio の `~/.lmstudio/models`、Ollama の `~/.ollama/models`、Jan の `Application Support/Jan/data`）
- `Models/` は Time Machine のバックアップから外す。取り直せるものを毎回 8.6 GB バックアップしない（ダウンロードのときと、「置き場所を開く」でフォルダを作るときに `ModelDownload.makeModelsFolder` が付ける）

どのフォルダを使うかは、次の順に決める。

1. 環境変数 `BONSAI_MODEL_DIR`（開発用。ベンチ・評価・試験用のコピー）
2. 画面の「ほかの場所にあるモデルを使う…」で選んだフォルダ（外付け SSD など。UserDefaults の `modelFolder`）
3. 標準の場所（ライブラリのフォルダの `Models/`。`BONSAI_LIBRARY` を指定したコピーは、そのライブラリの `Models/`）

## 2. 何があれば使えるか

フォルダに次の 6 つのファイルがあり、大きさが下の表と同じで、`config.json` の `model_type` が `prism_hadamard_qwen35` なら使える。読み込みに使うのはこの 6 つだけ（2026-10-13 に、この 6 つだけを置いたフォルダで読み込めて、同じ速さで動くことを確かめた）。

| ファイル | 大きさ（バイト） |
|---|---|
| `config.json` | 58,145 |
| `generation_config.json` | 202 |
| `chat_template.jinja` | 8,952 |
| `tokenizer.json` | 12,809,320 |
| `tokenizer_config.json` | 17,928 |
| `model.safetensors` | 8,595,477,990 |

- 大きさと SHA-256 は、モデルの配布元が付けている `files.json` の値（Hugging Face の `prism-ml/Ternary-Bonsai-2-27B-mlx-2bit`、版 `fcba37d`）。アプリがこの表を持つ（`ModelPack.bonsai2`）
- ほかのファイル（README、`runtime/` など）はあってもなくてもよい。Hugging Face のフォルダをそのまま置いても、6 つだけ置いてもよい
- 起動のたびに確かめるのは「ある・大きさが合う・種類が合う」だけ（ファイルの情報を読むだけなので一瞬）
- 中身が合っているか（SHA-256）は、アプリが自分でダウンロードしたときに 1 回だけ確かめる（8.6 GB を読むので、この Mac で約 16 秒）。コピーや選んだフォルダの中身が壊れていれば、読み込みのときのエラーとして出る

## 3. ないとき・足りないとき

起動の画面に、何が足りないかと、入れ方を 3 つ出す。

- 足りないもの: 「モデルがありません」「model.safetensors が途中までしかありません（4.1 / 8.6 GB）」「tokenizer.json がありません」「このフォルダは別のモデルです」を区別する
- 入れ方:
  1. **ダウンロードする（8.6 GB）**: Hugging Face から取る。進み具合と残り時間を出し、止めることができ、止めても続きから取れる。始める前に空き容量を確かめる
  2. **別の Mac からコピーする**: 別の Mac の同じ場所にある `Ternary-Bonsai-2-27B-mlx-2bit` フォルダを、この Mac の同じ場所に置く。「置き場所を開く」で Finder にそのフォルダを出す。置き終わると自動で読み込みを始める（2 秒ごとに確かめ、2 回続けて同じ大きさで揃っていたら始める。Finder がコピーしている途中で読まないため）
  3. **ほかの場所にあるモデルを使う…**: フォルダを選ぶ。使えるかどうかをその場で確かめ、使えるならそのフォルダを覚える

## 4. ダウンロード

- 取り先は `https://huggingface.co/prism-ml/Ternary-Bonsai-2-27B-mlx-2bit/resolve/<版>/<ファイル>`。版を固定するので、取れるものは常に 2. の表と同じ。モデルを新しくするときは、アプリの表と版を一緒に変える
- 途中のファイルは `Models/.download/Ternary-Bonsai-2-27B-mlx-2bit/` に置く。止めたり失敗したりしても残し、次は続きから取る（HTTP の Range）
- 6 つ揃って SHA-256 が合ったら、標準の場所へ移す（途中のものが標準の場所に見えることはない）。合わなければ、そのファイルを消して知らせる
- 空き容量が「残りの大きさ＋1 GB」より少なければ始めない
- 9.4 MB/s（2026-10-13、この Mac）で約 15 分。止めて続きから取れること、取り終えて確かめ、置いて自動で読み込むところまで、確認用のアプリで確かめた

## 5. ほかの Mac へ

- アプリ: Developer ID で署名し、公証して渡す（別の作業）
- モデル: その Mac でダウンロードするか、`Models/` の中のフォルダをコピーして同じ場所に置く
- 会話は運ばない（Mac の外に出さない）

## 6. 部品

- AgentCore: `ModelPack`（何がどんな大きさであればよいか、取り先）、`ModelPackStatus`（フォルダを確かめた結果）、`ModelDownload`（取って、確かめて、置く）、`FileFetch`（1 つのファイルを続きから取る）。`ModelHost` は読み込む前に確かめ、足りなければ `AgentError.modelNotReady` を投げる
- AgentUI: `ModelSetup`（画面の状態: ダウンロード中、コピー待ち、選ぶ）、`ModelSetupView`
- AgentApp: `ModelFolderStorage`（1. の順でフォルダを決め、選んだフォルダを覚える）
