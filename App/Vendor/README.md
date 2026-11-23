# Vendor/mlx-swift-lm

本家の mlx-swift-lm のリリース 3.33.0 に、こちらの変更を足した版を置いている。Bonsai 2 27B 対応（PR #630）は 3.33.0 に入っている。手を加えたのは下の「手を加えた箇所」の 6 か所（既存 4 ファイルと新規 2 ファイル、それぞれのテスト）だけ。

- 土台: 本家のタグ `3.33.0`（`ca661dc`、2026-11-17）。下のパッチを当てて載せ直した（2026-11-24）。直したのは 3 か所: `ToolCallFormat.swift` は本家が `case` の並びに `.miniCPM5` を足したので手で当てた。`ChatMLMessageAlignmentRule` は、本家が `PromptCacheState` の `hasDraftCache`・`draftCacheIsAligned` を `speculativeReuseCapability` にまとめたので、本家の Harmony・Onyx の規則と同じく `canContinueWithoutRebuild` で見るようにした。足した初期化は、本家のキャッシュから始める初期化と同じく、受け取ったキャッシュを先に `eval` するようにした（応答ごとに別のスレッドでキャッシュを使うため）。AgentCore では、`Generation` に増えた `.reasoning`・`.steering` を読み飛ばすようにした
- 3.33.0 から、考える部分（`AgentConfig.thinking`。既定は切で、画面からは入れられない）は答えの文字列ではなく `Chat.Message` の `reasoning`（`package`）に入る。`history()` から書き留める会話には残らないので、考える設定で保存した会話を開き直すと、直前のターンの描き直しが保存したキャッシュと合わず、読み直しになることがある。考える設定を使うときは、local addition 4 に `reasoning` の読み出しを足して保存する
- Bonsai 2 対応: https://github.com/ml-explore/mlx-swift-lm/pull/630 （feat(models): add Bonsai 2 27B support）。2026-11-17 に `e589f33` としてマージされた。中身はそれまで cherry-pick で載せていた作者のブランチの `a3596e4` と同じ（`PrismHadamardQwen35.swift` の LLM 版と VLM 版、`HadamardQuantized.swift` で差がない）
- それまでの土台: 本家の main `991266a`（2026-10-24）に `a3596e4` を cherry-pick したもの。その前は 2026-10-12 の `4cc55044`、2026-10-08 の `3615fe4`、3.32.3
- テストは `xcodebuild … -scheme mlx-swift-lm-Package test -only-testing:MLXLMTests/<Suite>` で走らせる。`swift test` は Metal のシェーダーを作れないので、GPU を使うテストが「default metallib が見つからない」で止まる
- `.git` は消してある。上の階層を git で管理したときに、中身のない入れ子リポジトリにならないようにするため。
- mlx-swift は本家の要件どおり `.upToNextMinor(from: "0.33.0")`。それまでは #499（evalLock と globalStreams のロックの取り合いで止まることがある）の直しを入れるために main の `1e61d9c` に固定していた（local addition 8）。0.33.0 にはその直しが入っているので、固定はやめた

## 本家の API で置き換えられるか（2026-10-13 に確かめ、2026-10-26・2026-11-24 に再確認）

本家の新しい API を 1 つずつ見たが、どれも置き換えにはならなかった。2026-10-26 の 19 コミット（#714 `observe()`/`GenerationTransformer`、#710、#619 ストリーミングのデトークナイザ、#622/#701 KVCache の登録表）にも、3.33.0 までの 57 コミット（#563 考える部分を `.reasoning` で別に流す、#608 途中での舵取り、#581 Qwen の MTP など）にも置き換えになるものはない。保存したキャッシュの型名（`KVCacheSimple`・`MambaCache`）は登録表でも同じ名前なので、保存済みの指示文のキャッシュと会話のキャッシュはそのまま読める。
- 1（キャッシュと「それが持つトークン列」から始める初期化）: #641 の `fork(history:)` は、セッションの持つキャッシュを写して別の会話を始める。ただ、写す元のセッションが「どのトークン列を持っているか」を知っている必要があり、それを知るのは会話を 1 回答えたセッションだけ。保存したキャッシュ（指示文の分・会話の分）から作ったセッションは知らない（`init(promptCache:)` は記録なしの続き書きになる）。答えた後のセッションを写しても、Bonsai の Mamba 層は巻き戻せないので、指示文の後ろだけを使うことはできない
- 2（キャッシュをトークン列と一緒に保存）: `saveCache(to:)` は今もトークン列を保存しない
- 3（`history()`）・4（`toolCalls`・`toolResult`）: セッションのメッセージ列を外から読む手段は今もない。`Chat.Message.Tool.calls` は `package` のまま
- 5（`ChatMLMessageAlignmentRule`）: `promptCacheReuseRules` は `.qwen35` に今も何も返さない。#663 は考える部分（reasoning）の書き戻しの直しで、ツール呼び出しの書き戻しのずれは扱わない。3.33.0 の後に main に入った #716 は、巻き戻せないキャッシュでも「ツールの結果に答える直前」の状態を取っておき、テンプレートが答えを書き換えたときにそこから読み直す。同じずれを扱うが、答えた部分を読み直す分だけ遅く、取っておく状態の分だけメモリも使う。リリースに入ったら、この規則と比べて決める
- 6（回転の前処理のカーネル）: 回転付きの層は 3.33.0 に入ったが、前処理は今も標準の演算 3 発のまま
- #644（読み込み前に、使い回せたトークン数を知らせる `PrefillParameters.prefix`）は置き換えではないが、長い入力を読む間の進み具合を画面に出すときに使える

## 手を加えた箇所

`Libraries/MLXLMCommon/ChatSession.swift` に初期化・保存・履歴の関数を 1 つずつ、`Chat.swift` に読み出し用のプロパティを 2 つ、`Tool/` にキャッシュ再利用の規則を 1 つ足し、`HadamardQuantized.swift` の回転の前処理を 1 つの Metal カーネルに替えた（`BEGIN local addition` 〜 `END local addition` と `… 2`〜`… 6`、差分は `Vendor/mlx-swift-lm-local.patch`）。

- 何のため: 会話の最初の部分（指示文とツールの説明。親で約 1,600 トークン、web エージェントで約 650 トークン）の計算結果を保存しておき、新しい会話をそこから始めるため（AgentCore の `Prelude`）。新しい会話ごとの読み込み（親で約 14 秒）がなくなる
- なぜ足したか: もとからある「キャッシュから始める」初期化は会話の記録を持たないため、ツールの説明を毎回付け直してしまい、ツールを使う会話には使えない。足した初期化は「キャッシュが持っているトークン」を記録として一緒に受け取るので、ターンの間と同じ仕組みで、続きの部分だけを計算する
- 保存した会話を開き直すとき（AgentCore の `HistoryEntry`）は、同じ初期化に `history:`（会話のメッセージ列）も渡す。最初のターンで、指示文とツールの後にその履歴を並べて描き、キャッシュにあるトークンの続きだけを計算する
- もう 1 つ、`saveConversationCache(to:metadata:)` を足した（`BEGIN local addition 2`）。今の KV とモデルの状態を、キャッシュが持つトークン列（メタデータ `tokens`）と一緒に保存する。もとからある `saveCache(to:)` はトークン列を保存しないので、開き直すと指示文から読み直しになる。保存したものは上の初期化に `promptCache:`・`cachedTokens:`・`history:` として渡し、新しいメッセージだけを計算する（AgentCore の `SessionStart.saved`）
- `history()` を足した（`BEGIN local addition 3`）。セッションが持つメッセージ列（初期化で渡した `history:` と、その後のターン）を返す。会話を保存するときはこれを写す。会話側で自分で書き留めると、実行係が付いているときにセッションがツール呼び出しを外に出さないので呼び出しが抜け、開き直したときの描き直しが保存した計算と合わなくなる
- `Chat.swift` の `Message.Tool` に `toolCalls`・`toolResult` を足した（`BEGIN local addition 4`）。もとの `calls` はパッケージの中からしか読めないので、上のメッセージ列から呼び出しと結果を読み出せるようにした
- `Tool/Parsers/ChatMLMessageAlignmentRule.swift` を足し、`ToolCallFormat.promptCacheReuseRules` で `xmlFunction`・`qwen35` がそれを返すようにした（`BEGIN local addition 5`、テストは `Tests/MLXLMTests/ChatMLMessageAlignmentRuleTests.swift`）。テンプレートがアシスタントのツール呼び出しを書き戻すと、モデルが生成したトークン列と一致しないことがある（引数の順序や書式）。Bonsai の Mamba 層は巻き戻せないので、それまでは会話全体の読み直し（約 17 秒、回答の 8.6%）になっていた。この規則は `<|im_start|>` ごとにメッセージを区切り、ユーザー・システム・ツールのメッセージが同じでアシスタントのメッセージだけが違うときに、キャッシュが持つ生成済みの形をそのまま残して、その後ろの描画分（ツールの結果・次のメッセージ・生成の頭）だけを足す。読み直しの原因になる差はアシスタントのメッセージの中にしかないので、その後のターンでも同じ規則で続く
- `FusedSignedHadamard.swift` を足し、`HadamardQuantized.swift` の `SignedBlockHadamard.forward` がそれを先に試すようにした（`BEGIN local addition 6`、テストは `Tests/MLXLMTests/FusedSignedHadamardTests.swift`）。回転付きの線形層は、入力の符号反転・ブロック Hadamard 変換・型の戻しを標準の演算 3 発（融合された cast·multiply、Hadamard カーネル、cast）で行っていて、1 トークンに約 400 本あるので M1 Max では 50 ms のうち 5 ms がその発行に消えていた。Metal カーネル 1 つにまとめた（ブロックを 32 列の表として、SIMD グループ内の交換で各行を変換し、共有メモリで転置して各列を変換する。同期は 1 回）。デコードは 20.1→21.4 tok/s（M1 Max 24 コア、512 トークン入力）。float16 か float32 の入力、float32 の符号、ブロック 32〜1024 のときだけ使い、それ以外は元の 3 発に戻る。計算は同じ float32 なので、差は足す順序による丸め（half で最後の 1 bit）だけ
- 新しい版に替えるとき: 同じ働きの API が本家に入っていればそれに替える。なければ、本家を clone して新しい版のタグに `patch -p1 < Vendor/mlx-swift-lm-local.patch` で当て直す（3.33.0 は当たらなかった 1 か所を手で直した）。差分が大きくずれたときは、今の版のタグに「このフォルダの中身をコミットしたもの」を作り、新しい版に cherry-pick すると 3-way でまとまる。当て直したら、`.git` と `.swiftpm` を除いてこのフォルダに写し、`git diff <新しい版のタグ> <当て直した commit>` でこのパッチを作り直す。`AgentKit/Package.resolved` と `BonsaiAgent.xcodeproj` の `Package.resolved` も解決し直す

## URL の依存に替えるには

Bonsai 2 対応は本家のリリースに入ったので、残っているのは上の 6 か所だけ。6 か所とも本家の API で置き換えられるようになったら（1〜4 の初期化・保存・履歴・読み出しが要。5 と 6 は速さのため）:

1. このフォルダ（`Vendor/mlx-swift-lm`）とパッチを消す
2. `AgentKit/Package.swift` の
   `.package(path: "../Vendor/mlx-swift-lm", traits: [])` を
   `.package(url: "https://github.com/ml-explore/mlx-swift-lm", from: "<その版>", traits: [])` に替える
3. AgentCore の呼び出しを本家の API に替える
4. `make test`・`make bench`・`make eval` で、動作と速さが変わっていないことを確かめる
