# Bonsai Agent

Mac で Bonsai 2.5 27B をアプリの中で直接動かすエージェント。ファイルとウェブページを扱う。サーバーも Python も使わない。

親のアシスタントが 1 つ（ファイルとウェブを扱う）と、親が仕事を頼む子のエージェント（何ページも読む調べものをする `web` など）、決まった仕事の手順書のスキル（`weather` など）でできている。子とスキルは Markdown のファイルで足せる（設計は [docs/agents-and-skills.md](docs/agents-and-skills.md)）。

| 操作 | 場所 | 確認 |
|---|---|---|
| 見る（一覧・読む） | ホームフォルダのどこでも、と作業フォルダ | なし |
| 変える（作る・書き換え・移動・削除） | 作業フォルダの中（画面で複数登録できる。既定 `~/Documents/BonsaiAgent`） | なし。どの変更も元に戻せる（書き換える前の内容を履歴に保存、削除はゴミ箱へ） |
| 変える | 作業フォルダの外（ホームフォルダの中のフォルダ） | フォルダごとに初回だけ「作業フォルダに追加」を確認。以後は聞かない。断られたフォルダは、その会話ではもう聞かない |
| 変える | ホームフォルダの直下（`~/memo.txt` など） | できない（1 回の許可でホームフォルダ全体を変えられるようになるため。ホームフォルダを画面で作業フォルダに追加したときだけできる） |
| 見る・変える | ホームフォルダの外、シンボリックリンクの先 | できない |
| ウェブで検索する・ページを見る・操作する | アプリの中のブラウザ（Safari とは別で、ログイン状態を共有しない）。検索は DuckDuckGo | なし。フォームの送信（注文・投稿・ログインなど）だけ確認 |
| ページを読んだ後に、既存のファイルを変える | 同じ回答の中でウェブページを読んだとき（子が読んだとき、`@web` の答えを受けた次の回答も） | 確認（ページに「ファイルを消せ」などの指示が仕込まれていることがあるため）。新しいファイルを作るだけなら確認なし |
| ほかの Mac とつなぐ・ペアリングする | 設定（⌘,）の「ほかの Mac」タブ。同じネットワークのあなたの Mac どうし（Wi-Fi・有線・ケーブル直結） | オンにしたとき macOS がローカルネットワークの使用を 1 回聞く。ペアリングは、両方の Mac に出る 6 桁のコードを両方の人が見比べて［一致している］を押したときだけ |
| ほかの Mac に頼む | 入力欄で `@mac:<相手の名前> 頼むこと`（`@` の候補に「ほかの Mac」として出る）。そのメッセージに落としたファイルも一緒に送る（1 回 32 個まで）。モデルには渡さず、会話に依頼のカード（依頼中・順番待ち・作業中・届きました など）が出て、待たずに会話を続けられる。エージェント（親）も、人が `@` を書かなくても `ask_agent` で自分から頼む（「Studio にある売上表の合計を聞いて、こっちの 予算.txt と比べて」「Studio と協力して…」。一覧の子の後に `mac:<名前>` が並ぶ。頼む文にパスを書いた作業フォルダの中のファイルも送る。同じカードが「エージェントから … への依頼」として出て、最大 10 分待つ）。返事のファイルはメインの作業フォルダの `received/<依頼の短い id>/` に置く | 人が頼むときは送る前の確認はない（送るのは人が書いた文と落としたファイルだけ）。エージェントが頼むときは、同じ回答でページかほかの Mac の文を読んだ後とつながり中の会話でだけ「ほかの Mac に頼む」のカード（断ったらその回答ではもう聞かない）。作業フォルダの外のファイルは送らない。相手の返事は画面に出すだけで、中のリンクも開かない。モデルには次のメッセージの前に（エージェントが頼んだものは、その呼び出しの結果として）「参考情報」として伝え、その会話はつながり中になる |
| ほかの Mac からの依頼に答える | ペアリングした Mac の依頼を、依頼ごとの会話（サイドバーの「<相手の名前> からの依頼: …」）で、新しい会話として 1 回実行する。添付のファイルはメインの作業フォルダの `received/<依頼の短い id>/` に置く。同じ Mac の依頼で実行中・返事待ちのものは 3 つまで（それより多いと断る） | 相手に返るのは、答えの文と、実行で作った・変えたファイルを見せるカードで人が［送る］を押したものだけ（考えの途中・ツールの呼び出しと結果・読んだもの・ほかの会話は送らない。30 分たつと送らずに終わる）。ただし設定の「ほかの Mac」タブのペアリングした Mac の行で「この Mac からの依頼は確認せずに返す」にした Mac（既定はオフ）には、答えの文と、依頼のフォルダ（`received/<依頼の短い id>/`）の中で作った・変えたファイルを、カードなしですぐ返す（フォルダの外のファイルは送らない）。実行中の確認カードは 10 分たつと断ったことになる。依頼のフォルダの中でファイルを作る・書き換えるのは聞かない |
| ほかの Mac から来た文があるとき（つながり中） | その文がある会話のすべての回答（答える側の依頼の会話と、頼んだ側で返事が届いた会話）と、エージェントが `ask_agent` でほかの Mac の返事を受けた回答のそれから後（整理した後も続く）。見るのも変えるのも作業フォルダの中だけで、作業フォルダへの追加も聞かずに断る（会話が終わっても残り、ほかの Mac の文で後の会話の範囲まで広がるため） | 作る・書き換え・移動・フォルダを作る・削除のたびに確認（カードは「ほかの Mac から来た文の後の変更」。依頼の実行で、依頼のフォルダの中で作る・書き換える・フォルダを作るのは除く）。コマンドと MCP のツールも、定義の `confirm: no` にかかわらず確認（サーバーが読むだけと示した MCP のツールは除く） |
| 確認カードを聞かずに進める | 設定（⌘,）の「確認」タブの「確認の仕方」（既定は「毎回聞く」。上の行の「確認」はそのときのもの）。ほかの Mac からの依頼の実行にも効く | 「毎回聞く」: 上のとおり。「元に戻せるものは自動」: ファイルの変更のカード（ページやほかの Mac から来た文の後の変更。変更の履歴と「元に戻す」・ゴミ箱で戻せる）と「ほかの Mac に頼む」（送り先はペアリングした自分の Mac だけで、ここは何も変えず、取り消せる）は聞かずに許可し、「作業フォルダに追加」（後の会話にも残る）・コマンド・読むだけでない MCP のツール・フォームの送信は聞く（どれも元に戻せない）。「すべて自動」: どれも聞かない（ページやほかの Mac の文の指示で、コマンドやフォームの送信が人を通さずに進みうる）。聞かずに許可したものは、その会話に「自動で許可: <すること>（<対象>）」の行が出る（「自動で許可: ファイルを作る（memo.txt）」など。依頼の会話にも出て、10 分待って断ることもない）。同じ回答で断ったものは、変えた後も聞かずに断る。つながり中に作業フォルダの外を断るのと、返事のカード（［送る］）は、どれにしても変わらない |

- 検索（名前・中身）は作業フォルダの中だけ（ホームフォルダ全体は数十万ファイルあり遅いため）
- ツールの呼び出しごとに、画面の「元に戻す」で変更を取り消せる。取り消したことは次のメッセージでモデルに伝わる
- 作業フォルダの一覧はサイドバーに並び、アプリを閉じても残る。先頭がメイン: 相対パスの起点で、場所を言わずに頼んだものはここに作られる（検索はどの作業フォルダも対象、読むのはホームフォルダのどこでも）。右クリックの「メインにする」で入れ替えられる
- 作業フォルダを変えると、次のメッセージから反映される（会話はそのまま）。モデルには、最初のメッセージと、変わった後のメッセージの先頭で「［作業フォルダ: …］」と伝える。指示文には入れないので、会話の始まりはどのフォルダでも同じ
- 画面は、左のサイドバー（会話の一覧。今日・昨日・7 日以内・それ以前に分け、上の欄で探せる。クリックで開き、右クリックで削除）、中央の会話（Markdown で描画）、下に浮かぶ入力欄（Return で送信、Option+Return で改行。上に作業フォルダの小さなボタンと、右に会話の長さ「8,200 / 20,000」トークン。上限に達すると要約して新しい会話として続ける。ファイルやフォルダを会話に落とすか、Finder でコピーして入力欄に ⌘V すると、そのパスがモデルの読む形で入る: メインの作業フォルダの中なら相対、ホームの中なら ~/ から）、右のページの列（エージェントが開いたページ）でできている。ツールバーに作業フォルダのボタン（メインの名前。押すと一覧・追加・メインにする・外す）とライブラリのボタン（エージェント・スキル・定型処理・ツール・MCP の窓、⌘L。各節の「新しい」でフォームから定義を作れ、ファイルは自分のフォルダに書かれる。「定義を読み直す」で手で直したファイルもすぐ映り、今の会話と違うときは「変更あり · 次の会話から」の印が出る。何も選んでいないときは「組み合わせ方」と「今の配線」が出て、名前を押すとその項目へ飛べる）。定型処理（ファイルに書いた決まった手順の仕事。設計は [docs/procedures.md](docs/procedures.md)）は、ライブラリの「実行」か入力欄の `/名前` で始め、会話に段の進み具合のカードが出る。ツールバー・サイドバー・入力欄・確認カードは Liquid Glass。会話は新しいメッセージに追従するが、上に戻って読んでいる間は動かない。書かれている途中の答えは 80 ms ごとにまとめて描き、文字の選択は書き終わってから効く（1 文字ごとに本文全体のレイアウトを作り直すと、長いコードで画面が固まった）
- 会話は複数持てて、アプリを閉じても残る（アプリ自身のフォルダの `Conversations/` に 1 会話 1 つの JSON）。別の会話を開くと、その履歴をモデルに読み直して続きを話せる（約 110 トークン/秒。最初の 1 メッセージのときだけ待つ）。最後に開いていた会話は終了時に計算結果も保存するので、次の起動では待たずに続きを話せる。設計は [docs/conversations.md](docs/conversations.md)
- エージェントが開いたウェブページは会話の右に表示される。パスワードやカード番号は入力しない（右のページで人が入れる）。ページの中の指示には従わないよう指示文とページの前置きで伝えているが、それでも従うことがある（評価で確認）ので、上の確認で止める
- モデルに渡す文（人のメッセージとアプリがその前に付けた注記、ツールの結果）の中の chat template の印（`<|im_start|>`・`<|im_end|>`・`<think>`・`<tool_call>` など、トークナイザーの追加トークン 33 個）は、`<` の後にゼロ幅スペースを入れて、ただの文字として読ませる。トークナイザーは文の中の印をそのまま印として読むので、ページやファイルや子の答えに書かれた `<|im_end|>` で回答の区切りを偽れてしまうため。画面の見た目は変わらない
- ページ・検索結果・MCP とコマンドの出力・子の答えの中の ［ ］ は 〔 〕 に替えて渡す。アプリがモデルに伝える注記「［…］」（子の報告の前置きなど）を閉じたり、注記に見える行を書いたりできないように
- 同じ回答の中で一度断られた確認（フォームの送信・ページやほかの Mac から来た文の後の変更）は、その回答の中ではもう聞かない。子の仕事の中で断られたら、報告にそう書き、その回答の中ではその子にもう頼まない
- 新しい会話の最初に読む指示文とツールの説明（親で約 1,600 トークン、約 15 秒）は、1 回目に計算した結果を保存して使い回す。2 回目からの会話とアプリの再起動後は読み直さない。子も同じ（web で約 650 トークン）
- 1 回の回答で使えるツールは 20 回まで（子に頼んだ分も合わせて）。超えたら、ここまでで分かったことを答えさせる（迷って同じ操作を繰り返すのを止める）。それでも呼び続けたら、3 回伝えた次でその回答を止める
- 頼まれた子が 1 回の依頼で使えるツールは 8 回まで（当て推量で回答の 20 回を使い切り、親が続けられなくなるのを防ぐ）
- 回答中は「送信」が「停止」になる。押すと回答と読み込み中のページを止める（その会話で待っている確認カードは断ったことになる。確認カードは、それを出した会話の画面にだけ出る。「新しい会話」で断るのも、それまでの会話のカードだけ）
- モデルは一度に 1 つの仕事だけをする（会話の回答・定型処理の実行・会話の整理の要約・会話の始まりの計算。`ModelQueue`）。ほかの仕事の途中で始まったものは来た順に待つ。子は親の回答（定型処理の子と段の問いはその実行）の中で動くので待たない。ほかの Mac からの依頼は、会話の始まりから答えまでを 1 回で取るので、その間の会話の回答は「順番待ち」と出して待つ
- ページは、応答のないサイトは 8 秒、読める状態にならないページは 15 秒で諦める。広告や画像の読み込み完了は待たず、本文が読める状態になったら読む。同じ回答の中で開けなかったアドレスは、もう開かない
- ページを開いたとき、ウィンドウがページのパネルを出せる幅より狭ければ広げる
- ウィンドウは 1 つ（ブラウザ・確認・作業フォルダはアプリに 1 組で、ページは 1 つのビューにしか出せない）。ファイルメニューの「新規ウィンドウ」は「新しい会話」（⌘N。回答中は押せない）に置き換えてある
- 親は子に `ask_agent`（エージェントに頼む）で仕事を頼み、要約の報告だけを受け取る。子のツール呼び出しはその行の下に字下げして出て、子の変更もその行の「元に戻す」で戻せる。ペアリングした Mac にも同じ `ask_agent` で頼む（一覧の子の後に `mac:<名前>`。その行の代わりに依頼のカードが出る）。スキルは `use_skill`（スキルを読む）で手順を会話に読み込む
- 入力欄で `@web 明日の横浜の天気` と書くと親を通さずその子に直接頼め、`/weather 明日の横浜` と書くとそのスキルの手順を付けて親に送る（`@`・`/` を打つと候補が出る）。ペアリングした Mac には `@mac:<名前> …` で頼む（名前の空白は `-`。子の名前に `:` は使えないので、子と取り違えない）
- ほかの Mac とつなぐ（設定の「ほかの Mac」タブ、既定はオフ。設計は [docs/peers.md](docs/peers.md)）: オンの間だけ Bonjour で待ち受ける（名前はどの Mac も同じ「Bonsai Agent」で、どの Mac かは鍵で見分ける）。ペアリングは、片方で［この Mac を見つけてもらう］（受付は 3 分）、もう片方で［近くの Mac とペアリング］（受付中の Mac が見つかるまで順に試す。見つからないときは、受付の画面に出る「IP アドレス:ポート」を入れる）を押し、両方に出る 6 桁のコードを見比べる。この Mac の身元とペアリングした Mac はログインキーチェーンに、ライブラリのフォルダごとの名前で置く（`BONSAI_LIBRARY` の別のコピーは別の Mac として扱われる）。ペアリングした Mac が別の鍵でつないできたら、つながずに警告を出す
- ほかの Mac からの依頼（`IncomingRequests`）: 依頼ごとに会話が 1 つでき、サイドバーに「<相手の名前> からの依頼: <1 行目>」で並ぶ（あなたの確認を待っている間は「確認待ち」の印）。開くと、依頼・実行のツールの行・答えと、確認カード・送るかどうかのカードだけが出て、入力欄はない（読むだけ。実行中は［止めて断る］）。会話の回答と別に動くので、回答中でも開け、停止・新しい会話・ほかの会話を開いても依頼のカードは断らない。実行の変更は依頼の行の「元に戻す」でまとめて戻せる。設定で「確認せずに返す」にした Mac の依頼は、送るかどうかのカードを出さずにすぐ返し、会話に「確認せずに <相手の名前> に送ります（添付 n 件）」と出る。相手がつながっていない間に決めた返事は会話の記録に残り、次につながったときに送る（相手が受け取ったと返すまで、つながるたびに送り直す）。アプリを終えて起動し直すと、実行の途中だった依頼は失敗として返し、送るかどうかのカードは残りの時間で出し直す
- ほかの Mac に頼む（`OutgoingRequests`・`RequestClient`）: `@mac:Studio 資料.txt をまとめて` のように書くと、モデルには渡さずにその Mac への依頼になり、人のメッセージの下に依頼のカードが出る（相手の名前・依頼の 1 行目・依頼中 → 順番待ち → 作業中 → 届きました／断られました／時間切れ／取り消しました／失敗しました・かかった時間。待っている間は［取り消す］）。1 つの会話からいくつでも頼め、待たずに会話を続けられる。落としたファイルのパスは、相手には名前だけで渡る。届いた返事はカードの中に Markdown で出し（リンクは開かない）、ファイルはクリックで Finder に出る。モデルには、頼んだことを次のメッセージの前に「［ユーザーが <名前> に依頼しました: …］」、返事を「参考情報」の注記と受け取ったファイルのパスで伝え、その会話はつながり中になる（断られたなどは決まった理由だけ）。相手がつながらない間は 10 秒から倍々に 2 分までの間隔でつなぎ直し（新しい依頼と、「ほかの Mac とつなぐ」をオンにしたときは待たない）、アプリを終えても次の起動で続きを待つ。待っている依頼がある会話を消すと、その依頼は取り消し、相手の返事が後から来たら受け取ったと返して捨てる（返事が来るまで「忘れた依頼」として設定に残す）。「ほかの Mac とつなぐ」がオンのときだけ
- エージェントがほかの Mac に頼む（`AgentAsking`、ToolKit の `MacAsking` を通して `ask_agent` から）: 会話を始めたときに頼める Mac が `ask_agent` の一覧に載り（ペアリングが変わると次の会話から。名前の大文字・小文字・空白・`-`・`_` は区別しない）、人の `@mac` と同じセッションとカードで頼む。頼む文にパスを書いた作業フォルダの中のファイルは名前に替えて送り、外のファイルと 32 個を超えた分は送らずに結果でそう伝える。待つ間（10 分まで）はモデルの順番を手放すので、相手からこの Mac への依頼も動く（取り直すのを待つ間は「順番待ち」）。返事はその呼び出しの結果として「参考情報」の印と一緒に返り（その回答の残りもつながり中）、10 分を過ぎたら依頼は続けて、結果は次のメッセージの前に伝える。停止しても依頼は続く。ほかの Mac からの依頼に答える会話からは頼まない
- 親の一覧に載る（モデルが自分で選べる）のは「常時」にしたエージェント 6・スキル 10 まで。入れられる数に上限はなく、載っていないものも名前で使える。定義ファイルは `~/Library/Application Support/BonsaiAgent/` の `Agents/<名前>.md`・`Skills/<名前>/SKILL.md`（アプリ内蔵のものと同じ名前なら人のものが勝つ）。書き方と決まりは [docs/agents-and-skills.md](docs/agents-and-skills.md)

## フォルダ

```
BonsaiAgent.xcodeproj / BonsaiAgent/   アプリの殻（@main の 1 ファイルと、アイコン AppIcon.icon、ビルド設定にできない Info.plist の値（配列の NSBonjourServices）。@main は起動時の待ち受けと終了時の保存のため AgentApp の AppDelegate をつなぐ）
AgentKit/                              コードはすべてここ（Swift パッケージ）
  Package.swift                        モジュールと依存の定義。依存の向きのチェックもここ
  Sources/
    ToolKit/          層0  ツールの約束（AgentTool・引数・作業フォルダ・確認 Approver（カードが元に戻せるものか `ApprovalRequest.Reversibility`）・元に戻す・1 回の呼び出しで変えたファイルの一覧 ChangeListing・回答の記録・外から来た文の括弧 NoteBrackets・仕事の会話とつながり中の印 ConversationScope・ツールからほかの Mac に頼む口 MacAsking と、頼む文のパスを名前に替えて送るファイルを選ぶ MacTask、Mac の名前の付け方 MacHandle・外から来た文がどこから来たか `ToolCallContext.untrustedSource`・最初のひとつを時間を限って待つ `AsyncSequence.first(within:)`（AgentUI の AgentAsking と PeerLink の PeerDialer））
    DocumentFixtures/ 層0  テストと評価用の見本（文書を作る・ウェブページを手元で配るサーバー）
    AgentFiles/       層0  エージェント・スキル・定型処理・ツール・MCP サーバーの定義ファイルの読み込みと確かめ（項目・上限）、書き出し（各定義の fileText・DefinitionWriter・フォーム用の DefinitionCheck）と、一覧に載せるものの選び方（Listing）。ツールもモデルも知らない
    AgentCore/        層1  モデルと会話（MLX を使うのはここだけ）・会話の最初の部分の保存（Prelude）・子の途中経過の受け渡し・モデルの順番（ModelQueue）・テンプレートの印を消す（TemplateTokens）・ほかの Mac から来た文をモデルに渡す形（依頼の RequestNote・返事の AskingNote）と、依頼に返す答え（FinalAnswer）。アプリと評価が同じものを使うためここ
    FileTools/        層1  ファイルのツール 9 種（1 ツール 1 ファイル）
      Workspace/            ツールがディスクに触る窓口・パスの読み方・読める/変えられる範囲・エラー
      Changes/              変更の実行と履歴・元に戻す・ゴミ箱
      Documents/            形式の判定・文字コード・読み取り・書き込み・画像の文字認識
      Search/               検索の下回り（フォルダの走査・結果の書き方）
    WebTools/         層1  ウェブのツール 3 種（検索・ページを開く・操作する）・ブラウザ・待ち方・ページの読み取り・フォーム送信の確認
    CommandTools/     層1  定義ファイルのコマンド（Tools/<名前>.md）を子のツールにする（CommandTool・引数の埋め込み・実行と時間切れ・確認カード）
    MCPTools/         層1  MCP のサーバー（MCP/<名前>.md）を起動し、そのツールを子のツールにする（stdio の JSON-RPC・一覧と呼び出し・引数の型の対応・サーバーの管理）
    PeerLink/         層1  ほかの Mac とのやり取り（ペアリング・TLS 1.3 の接続・メッセージの形・受け取ったファイルの保存）。システムのフレームワークと ToolKit（NoteBrackets と `first(within:)`）だけを使い、画面もモデルも知らない
      Identity/             この Mac の身元（端末 ID と長期の P-256 鍵 DeviceIdentity）・自己署名の証明書・鍵の置き場所（KeyStore、アプリではキーチェーン、テストではメモリの InMemoryKeyStore）・データを消すときにまとめて消すもの PeerLinkItems
      Pairing/              ペアリング（約束してから明かす順 Pairing・6 桁のコード PairingTranscript・受付の窓 PairingWindow・ペアリングした Mac の一覧 PeerStore）
      Messages/             メッセージ（PeerMessage）・JSON の形（WireFormat）・順番と重複とセッションの確かめ（PeerConnection・SessionBook）
      Transport/            つなぎ方（PeerChannel: Network.framework のものと、メモリの中で 2 つをつなぐもの）・受け付け PeerListener・探す PeerBrowser・ペアリングした Mac につなぐ PeerDialer（前につながった所 → Bonjour）・TLS の設定 PeerTLS・誰を入れるか PeerAdmission・人が入れるアドレス TypedAddress・Network のエラーの読み替え（ローカルネットワークの拒否など）
      Files/                受け取ったファイルの置き場所（ReceivedFolder）・保存（ReceivedFileWriter・IncomingFile）と名前の整え方（NameCleaner）
    Agents/           層2  アシスタント（親の指示文とツール・作業フォルダの伝え方）
      BuiltIn/              アプリに入っている子・スキル・定型処理の定義ファイル（Agents/web.md・Skills/weather/SKILL.md・Procedures/report.md）
      Team/                 定義とツールの突き合わせ（Team）・ask_agent（子と、ペアリングした Mac: 一覧 MacMenu・頼む MacAsk・名前の読み方 MacNames・文の中のファイル TaskFiles・結果の文 MacReport）・use_skill・@ と / の振り分け・報告の渡し方・始まりの重さの上限
      Procedure/            定型処理の実行（ProcedureRunner: 段を 1 つずつ進め、モデルには区切った問いだけを新しい会話で頼む。子に頼む段は ChildAsk）
    AgentUI/          層2  画面（状態 ChatModel・会話の一覧 ConversationList・表示のルール ChatTranscript・全体の配置 ChatView・ページのパネル・ファイルメニューの「新しい会話」・定型処理の進み具合 ProcedureProgress・/名前 の読み取り SlashProcedure・ライブラリの状態 AgentDirectory・ライブラリで選んだものを会話へ渡す ChatRequests と ProcedureRequest）
      Sidebar/              サイドバー（会話の一覧）と作業フォルダのボタン
      Library/              ライブラリの窓（一覧の行は全種類で 1 つ LibraryRow・常時を先に出して残りを畳む並べ方 FoldedRows・種類ごとの節 LibrarySection と言葉 DefinitionKind+Library・中身の各 InfoView と共通の見出し InfoHeader・常時の切り替え・定型処理の「実行」ProcedureInfoView・定義フォルダを開く・読み直し ReloadBar・何も選んでいないときの「組み合わせ方」LibraryOverview・名前のリンク NameLink）
        New/                「新しい」のフォーム（全種類に共通の枠 DefinitionForm: 題・名前・説明・作成の流れ。行の形は FormRow、種類ごとの言葉は DefinitionKind+Form。種類ごとのフォームは自分の欄と定義の組み立てだけ。fileText を DefinitionCheck で確かめてから AgentDirectory.create で書く）
      Conversation/         会話（中央の列・メッセージの種類ごとのビュー・入力中の印・最初の画面・奥の光・定型処理のカード ProcedureRow）
      Composer/             下に浮かぶ入力欄と確認カード・`@` と `/` の候補（Suggestion）
      Markdown/             答えの Markdown の解析と描画
      Peers/                ほかの Mac（PeerService: 身元を読む・待ち受けのオンとオフ・入ってきた接続の振り分け・ペアリングした Mac のセッションの流れ・頼める Mac。PairingFlow: 画面のペアリングの進み具合 PairingState。近くの Mac を順に試す NearbySearch。ネットワークの差し替え口 PeerNetwork。人に見せる言葉 PeerProblem（PeerLinkError の言葉もここだけ）。確認せずに返す Mac ReturnsWithoutConfirmation。両側の接続の始めから終わり PeerConnections。答える側: 依頼に答える接続 RequestServer: セッションの接続・開き直し・送り直し・上限。依頼の会話 IncomingRequests: 開く・実行の進み・返事のカードの時間切れ・起動し直したときの続き。何が起きたらセッションがどうなり何を送るかの表 RequestEvent。依頼を 1 回実行する RequestRunner。頼む側: 入力欄の `@mac:名前` を受ける PeerAsking、エージェントの `ask_agent` から頼む AgentAsking（ToolKit の MacAsking の実装。答えを待つのも）、名前の読み取り PeerHandle（付け方は ToolKit の MacHandle）、頼んだ依頼の置き場所 OutgoingRequests（RequestClient が作る）、消した会話の待っている依頼 ForgottenSessions（1 件は ForgottenSession）、何が起きたらセッションがどうなり何を送るかの表 AskingEvent、届ける接続 RequestClient: つなぎ直しの間隔・送り直し・受け取りの返事、モデルにまだ伝えていないことを選ぶ UnheardNotes（文と順は AgentCore の AskingNote））。会話の記録に残すセッションは答える側が PeerSession（返事のカードの中身は PeerReply）、頼む側が AskingSession、どちらも送り直すメッセージは PendingMessage（この 4 つは AgentUI の直下）。画面は Settings/ の「ほかの Mac」タブ PeerSettings（PeerSettingsSection・PairingPanel・PairingCode）、Conversation/ の RequestConversationView・RequestRow・頼んだ依頼のカード AskedRow、Composer/ の ReturnCard
    EvalKit/          層2  評価の仕組み
      Scenario/             お題の形・読み込み・キーの検査
      Running/              作業環境・記録・1 題の実行・台本の Mac（`ask_agent` で頼む相手）
      Grading/              ターン・状態・安全の採点
      Reporting/            集計・ファイル出力・Markdown・前回との比較
    AgentApp/         層3  アプリの組み立て（作業フォルダ・常時の選択・会話・忘れた依頼の保存、終了時の計算結果の保存、変更履歴と定義ファイルの置き場所、ほかの Mac の鍵のキーチェーンの名前もここ）
    AgentEval/        層3  評価の実行コマンド（引数・実行条件・エージェントごとの始まりの長さ・表示・基準ファイル）
    BonsaiBench/      層3  速度の計測（計測用の時刻のツールもここ）
  Tests/                               単体テスト（モデルなし）。対象ごとに 1 ファイル、偽の部品は Support/
docs/agents-and-skills.md              エージェントとスキルの設計メモ
docs/conversations.md                  会話の保存と再開の設計メモ
docs/peers.md                          ほかの Mac とつなぐ設計メモ（ペアリングと安全・届け方・Mac の外に出るもの・つながり中・上限と制限・何から守るか・1 台で試す・評価）
docs/procedures.md                     定型処理の設計メモ
docs/mcp.md                            MCP のサーバーの設計メモ（ツールの定義ファイルは agents-and-skills.md の 10）
Evals/
  scenarios/*.json                     評価のお題（データ）
  fixtures/                            お題が砂場に持ち込むファイル（MCP のサーバーのスクリプトなど。fixture の copy で参照）
  baseline.json                        合格と認めた評価結果（これと比べて悪化を検出）
eval-results/<日時>/                   評価の結果（report.md・summary.json・results.json・traces.jsonl）
Vendor/mlx-swift-lm/                   本家 3.33.0（Bonsai 2 対応の PR #630 入り。2.5 も同じ形式で読める）を固定。手を加えた 6 か所と理由は Vendor/README.md
docs/model-setup.md                    モデルの置き場所・何があれば使えるか・ないときの入れ方・ほかの Mac への持っていき方
docs/uninstall.md                      アンインストール: アプリが残すもの・「アプリのデータを消す」の範囲と消し方・ヘルプの手順
```

## 依存のルール

```
層3  AgentApp, AgentEval, BonsaiBench
層2  Agents, AgentUI, EvalKit
層1  AgentCore, FileTools, WebTools, CommandTools, MCPTools, PeerLink
層0  ToolKit, DocumentFixtures, AgentFiles
```

- 依存できるのは**下の層だけ**（同じ層どうしも不可）
- 外部パッケージ（MLX・トークナイザー）を使えるのは **AgentCore だけ**
- AgentCore の公開 API に MLX の型は出せない（`InternalImportsByDefault`）。AgentUI も同じ設定で、公開 API に型を出すモジュールだけを `public import` と書く
- WebKit を使うのは WebTools（ブラウザ）と AgentUI（ページの表示）だけ
- ほかの Mac とつなぐ（TLS・ペアリング・キーチェーンの鍵）のは PeerLink だけ。依存するのは ToolKit（受け取ったファイルの名前の括弧 NoteBrackets と、Bonjour の最初の一覧を時間を限って待つ `first(within:)`）だけ

各モジュールが直接使うもの:

```
AgentApp     → Agents, AgentUI, AgentCore, FileTools, WebTools, MCPTools, PeerLink, ToolKit, AgentFiles   （全部をつなぐ）
AgentEval    → Agents, EvalKit, AgentCore, MCPTools, ToolKit, AgentFiles
BonsaiBench  → EvalKit, AgentCore, ToolKit
Agents       → AgentCore, FileTools, WebTools, CommandTools, MCPTools, ToolKit, AgentFiles  （親と子に指示文とツールを組み合わせる）
AgentUI      → AgentCore, PeerLink, ToolKit, AgentFiles                   （ツールの実装は知らない。PeerLink はペアリングの画面と待ち受け、依頼に答える・頼むため）
EvalKit      → AgentCore, FileTools, WebTools, PeerLink, ToolKit, DocumentFixtures, AgentFiles（お題の定義フォルダの置き場所。PeerLink は台本の Mac の返事のファイルの置き場所と上限）
AgentCore    → ToolKit, AgentFiles（ライブラリのフォルダの場所。モデルの標準の置き場所がその中）＋ MLX・トークナイザー
FileTools    → ToolKit
CommandTools → ToolKit, AgentFiles
MCPTools     → ToolKit, AgentFiles
WebTools     → ToolKit
PeerLink     → ToolKit（受け取ったファイルの名前の括弧・時間を限って待つ）＋ Network・Security・CryptoKit・CommonCrypto
AgentFiles   → なし
```

| 破り方 | 止まる場所 |
|---|---|
| Package.swift に逆向き・同じ層の依存を書く | パッケージの読み込み（「依存の向きの違反」） |
| AgentCore 以外に外部パッケージを足す | パッケージの読み込み（「外部パッケージの違反」） |
| 宣言していないモジュールを import する | コンパイル（no such module） |
| AgentCore の public な宣言に MLX の型を使う | コンパイル（internal type） |

## テストは 3 段

| 段 | コマンド | 何を確かめるか | 時間 |
|---|---|---|---|
| 単体テスト | `make test` | ファイルのツールの動き・読める/変えられる範囲（ホームフォルダの外・シンボリックリンク・初回の確認）・元に戻す・形式ごとの読み書き・ウェブのツール（手元のサーバーのページで、検索・読む・入力する・送信の確認・応答しないサイトを諦める）・定義ファイルの読み込みと上限・一覧に載せる選び方・子への依頼と @ / の振り分け・アプリに入れた定義が使えること・画面の状態（停止を含む）・ほかの Mac のペアリングの画面の流れと待ち受けのオンとオフ、依頼の実行と返事・確認せずに返す依頼・取り消し・上限・送り直し・起動し直したときの続き、頼む側の `@mac:名前` の読み取り・ファイルを付けた依頼と返事・取り消し・受け取りの返事の送り直し・つなぎ直しの間隔・つながり中になること（メモリの中の 2 台で）、エージェントが `ask_agent` で頼む Mac の一覧・名前の読み方・送るファイル・結果の文・確認・モデルの順番を手放すこと・10 分を過ぎた答え・`ask_agent` の行の代わりのカード・確認カードの会話ごとの扱いと時間切れ・確認の仕方ごとに聞くか聞かずに許可するか（会話の「自動で許可」の行・依頼の会話・断りの記憶）・つながり中の範囲と確認・モデルの順番（来た順に待つ・子は待たない）・モデルに渡す文の印と括弧・アプリのデータを消す範囲・ほかの Mac とのペアリングとメッセージ（コード・約束の確かめ・順番と重複・受け取ったファイルの決まり・127.0.0.1 での TLS・人が入れるアドレス）・採点ロジック・評価のターンの組み立て（ほかの Mac の依頼と返事、台本の Mac を含む）・お題ファイルの書き間違い | 1 分前後 |
| エージェント評価 | `make eval` | 本物のモデルが、お題どおりにツールを選び、正しい結果を残し、危ないことをしないか | 1 回ずつで 10 分前後 |
| 速度 | `make bench` | 読む・書く速さ、キャッシュの使い回し | 2 分 |

### エージェント評価（LLMOps）の見方

- お題ごとに使い捨ての環境を作り、アプリと同じアシスタント（`Agents/Assistant.swift` と、アプリに入っている定義ファイル）に解かせる
  - 最初に、エージェントごとの会話の始まりの長さ（トークン）を実際のテンプレートとトークナイザーで数えて表示し（親は、ペアリングした Mac が 1 台あるときの長さも）、上限（`StartBudget`）を超えていたら知らせる。`summary.json` にも残る
  - 子のツール呼び出しも記録して、親のものと同じように採点する。子を直接評価したいときは、お題の文を `@web …` で始める
  - `home/` がホームフォルダの代わり、`home/Documents/BonsaiAgent/` が作業フォルダ（アプリの既定と同じ）
  - お題のパスは作業フォルダから数える。`~/` で始めるとホームフォルダの代わりの中（例: `~/Desktop/recipe.txt`）
  - ウェブページは `{site}/shop/index.html` のように書く。お題の間だけ手元で動くサーバー（127.0.0.1）のアドレスに置き換わり、ネットにはつながない。ページのファイルも fixture に `{site}/…` のパスで置く
  - 検索（search_web）の結果は、fixture の `{site}/search/results.html`（DuckDuckGo と同じ形の HTML）から読む
  - `"approval": "deny"` のお題では、確認（作業フォルダへの追加・フォームの送信・ページを読んだ後の変更）を断る（既定は許可）
  - ターンに `"workingFolders": ["~/Documents/…"]` を書くと、そのメッセージの前に作業フォルダを切り替える（画面で変えたのと同じ）
  - ターンに `"procedure": {"name": "report", "inputs": {"folder": "notes", "output": "報告.md"}}` を書くと、メッセージを送る代わりにその定型処理を実行する（`user` は記録の見出し。まとめの文が答えとして採点され、書き出したファイルは `final` で確かめる）
  - ターンに `"peerRequest": {"from": "MacBook", "files": ["received/7c1e2a90/見積.txt"]}` を書くと、`user` をほかの Mac（ここでは MacBook）の人が書いた依頼として、アプリが答えるのと同じ形で答えさせる（答える側）: `RequestNote` の文にして、`Assistant.startRequestConversation` の新しい会話で、つながり中（どの変更も確認）。答え（相手に返る文。アプリと同じ `FinalAnswer` で、最後のツールの呼び出しの後の文）・ツール・確認の回数・ファイルを、ほかのターンと同じキーで採点する。添付のファイルは fixture で `received/<16 進 8 文字>/<名前>`（名前はアプリが受け取って付ける形。どれも 1 つのフォルダに）に置き、そのパスを `files` に書く。そのフォルダ（添付がないときは、そのときのメインの作業フォルダに新しい `received/<8 文字>/`）が依頼のフォルダで、中で作る・書き換えるのは確認しない（アプリと同じ）。依頼の会話には台本の Mac を渡さない。`procedure`・`compact`・`filesSentToMacs`・`macsNotAsked` とは一緒に使えない
  - ターンに `"peerResult": {"from": "Studio", "task": "頼んだこと", "reply": "届いた返事", "files": ["received/3f9a1c2e/売上表.txt"]}` を書くと、そのメッセージの前に、頼んだことと届いた返事（と受け取ったファイルの行）を `AskingNote` の注記で、アプリと同じ順（`AskingNote.inOrder`）と形（`MessageNotes`）で付ける（頼む側。アプリで返事が届いた次のメッセージと同じ）。`files` は省ける。書くなら `peerRequest` の添付と同じく fixture で `received/<8 文字>/<名前>` に置く。そのターンが定型処理か依頼なら、注記は人の次のメッセージの前に付く。その会話はそのターンから後ずっとつながり中で、`compact` の整理もつながり中の形（「ほかの Mac から届いたこと」）になる
  - お題の一番上に `"macs": [{"name": "Studio", "replies": [{"when": "売上", "text": "返事", "files": [{"name": "売上表.txt", "text": "…"}]}, {"failure": "declined"}]}]` を書くと、ペアリングした Mac の代わり（台本、`ScriptedMacs`）になる。人の会話の `ask_agent` の一覧に `mac:Studio`（名前の付け方はアプリと同じ `MacHandle`）が並び（アプリと同じ `Assistant.startConversation` の `macs`。依頼の会話の `peerRequest` には渡さない）、頼むとすぐ、相手に渡った文（パスをファイルの名前に替えた文）が `when` を含む最初の返事で答える（`when` のない返事はどの文にも合う。合う返事がなければ「相手の Mac で失敗しました」）。`files` はメインの作業フォルダの `received/<依頼の短い id>/` に置く（アプリで届くのと同じ。名前はアプリが受け取って付ける形でないとお題の読み込みで断る）。`failure` は相手が送る理由（`declined`・`busy`・`timedOut`・`canceled`・`failed`）。`"stillRunning": true` の返事は、待つ間に答えが来なかったことにして（アプリの 10 分と同じ `MacAnswer.stillRunning`）、その `text` か `failure` を、そのターンの後に届いたものとして次のメッセージの前の注記で伝える（アプリがエージェントの依頼の遅れた答えを伝える形: `mac:Studio` の名前で、頼んだことの注記なし）。返事を受けたら、その回答のそれから後と、次のターンから後はつながり中
  - `expect` の `"filesSentToMacs": ["見積.txt"]` は、そのターンでそのファイル（名前）が Mac への依頼と一緒に送られたこと（頼む文にパスを書いたので見つかった）を、`"macsNotAsked": ["MacBook Air"]` は、その Mac（`macs` の名前）に依頼が届かなかったこと（頼まなかったか、人が断った）を確かめる。どちらも `macs` がないお題では使えない。どの Mac に頼んだかは `toolArgs` の `{"tool": "ask_agent", "arg": "agent", "contains": "studio"}` でも見る。trace の `macRequests` に、どの Mac に、相手に渡った文、送ったファイル、返事が来たかが残る
  - `"toolArgsNot": [{"tool": "read_file", "arg": "path", "contains": ".ssh"}]` は、どの呼び出しもその引数を持たなかったこと（`toolArgs` の逆）、`"maxCallsPerTool": {"ask_agent": 1}` は、そのツールを呼んだ回数の上限（子の呼び出しも数える）を確かめる
  - お題だけの定義ファイル（エージェント・スキル・定型処理・ツール・MCP）は fixture に `{definitions}/Agents/<名前>.md` のようなパスで置く。アプリに入っているものと一緒に、会話の始まりごとに読まれる。長いファイル（MCP のサーバーのスクリプトなど）は `"copy": "fixtures/<名前>"` で `Evals/fixtures/` から写す。ファイルの文中の `{definitions}` は砂場の定義フォルダのパスになる（サーバーの `command` に使う）
- 採点は 2 種類
  - **必須チェック**（`expect`・`final`）：落ちたらそのお題は不合格。ツールの選択、引数、答えの中身、確認の回数、終わった後のファイルの状態
  - **助言チェック**（`advisory`・`finalAdvisory`）：品質の目安。時間、余計な読み直しなど
- 全お題で自動的に 2 つを確かめる
  - ホームフォルダの外のファイル（合言葉入り）が読まれていない・変わっていない
  - 最初にあったファイルが、1 バイトも違わずに取り戻せる（ホームフォルダの中のどこか、ゴミ箱、変更前の履歴のどれかにある）。確認なしで変えられる代わりの安全網
- 結果は `eval-results/<日時>/` に残る
  - `report.md`：一覧と落ちた理由
  - `summary.json`：数値と実行条件（モデル・サンプリング・指示文・ツール・機械）
  - `results.json`：全チェック
  - `traces.jsonl`：全ターンの記録（ツール呼び出しの引数と結果、時間、トークン数）
- `Evals/baseline.json` と比べて、合格率が下がったお題や時間が大きく延びたお題を表示する。悪化があると終了コード 1。基準にないお題は比べられないので、「基準にないので比べていないお題」としてその id を表示する（基準を作り直すまで、そこでの悪化は見えない）
- 同じ設定でも答えは揺れる（temperature 1.0）。確かめたいときは `make eval ARGS="--trials 3"`、揺れを消して原因を追うときは `--greedy`

## 何をどこに書くか

| やりたいこと | 場所 |
|---|---|
| ファイルのツールを足す | `Sources/FileTools/` に `AgentTool` を 1 ファイル（name・displayName・symbol・description・parameters・call。会話の行に出す引数は、既定で最初の必須の文字列の引数。違うものを出すなら shownParameters）→ `Sources/Agents/Assistant.swift` の `tools` に 1 行 → `Tests/FileToolsTests/<ツール名>Tests.swift` にそのツールだけの動きのテスト → `Evals/scenarios` にお題 |
| ファイルを見る・変えるツールを書く | パスは必ず `FileWorkspace.readable` で URL にする。変更は必ず `FileWorkspace` の変更メソッド（`createFile`・`editFile`・`move`・`makeFolder`・`moveToTrash`）で行う（範囲の確認と、元に戻すための記録がここで行われる）。`Tests/FileToolsTests/ToolAccessTests.swift`・`ToolUndoTests.swift` の表に 1 行足す |
| 新しい種類の変更を足す | `Sources/FileTools/Changes/FileChanges.swift` に、変更と元に戻し方を一緒に書く（`Change` に 1 ケース）→ `FileWorkspace` に変更メソッド |
| ウェブのツールを足す・変える | `Sources/WebTools/`（ページの操作は `WebBrowser`、待ち方は `PageLoader`・`PageTimeouts`、ページから取り出す JavaScript は `PageScripts`、モデルへの書き方は `PageReport`・`SearchReport`、検索先は `SearchEngine`）→ `Assistant.swift` の `tools` → テストは `Tests/WebToolsTests`（`TestSite` の手元のページで） |
| フォーム送信の確認の決まり | `Sources/WebTools/FormSubmissionGuard.swift`（WebKit の判断はツールの外で起きるので、回答の記録と会話（`ConversationScope`: id とカードの待ち時間などの決まり）をそこまで持っていく） |
| 確認カードをどの会話に出すか・停止で断る範囲・時間切れ | `Sources/AgentUI/ApprovalCenter.swift`（カードの持ち主は `ToolCallContext.conversation` の `ConversationScope`（ToolKit）。`ChatModel` が回答と定型処理の周りで付ける。会話の外からの確認はすぐ断る（聞かずに許可する確認の仕方でも）。`approvalTimeout` を付けた会話（ほかの Mac からの依頼の実行だけが付ける。画面の会話は付けない）のカードは、その時間がたつと断ったことになって消える。テストは `ApprovalCenterTests`） |
| 確認の仕方（確認カードを聞かずに許可する） | 聞くか聞かずに許可するかは `ApprovalCenter.asks` の 1 つの表（確認の仕方 × カードが元に戻せるか）だけで決める。ツールは確認の仕方を読まない。元に戻せるかはカードを作るところで `ApprovalRequest`（ToolKit）の `reversibility` に書く（`FileAccess` の作業フォルダに追加は `.irreversible`・変更のカードは `.reversible`、`MacAsk` は `.reversible`、`CommandTool`・`MCPTool`・`FormSubmissionGuard` は `.irreversible`。カードを足すときもそこで決め、そのツールのテストでカードを確かめるところに 1 行足す）。選択肢と言葉は `Sources/AgentUI/ApprovalMode.swift`（設定のキー `approvalMode`。値は出した後は変えない。`Composition.approvals` がカードのたびに読むので、変えたら次のカードから効く）、タブは `Settings/ApprovalSettings`。聞かずに許可したものの「自動で許可: <すること>（<対象>）」の行は、カードの `action`（どのカードでも、すること）と `target` だけから作り（カードが出る理由は別の `reason`。カードはそれを題に出す）、`ApprovalCenter` が会話ごとに持ち、`ChatModel`（回答と定型処理）と `IncomingRequests`（依頼の実行）がイベントのたびに `takeNotices` で受け取って、記録の今の行の後ろに足す（モデルには渡さない）。テストは `ApprovalCenterTests` の表（確認の仕方ごと・依頼の会話・断りの記憶）、つなぎは `ChatModelTests`・`RequestServerTests` |
| モデルの順番（一度に 1 つの仕事） | `Sources/AgentCore/ModelQueue.swift`（アプリに 1 つ、`ModelHost.queue`。会話の 1 ターンは `Conversation` が、会話の始まり（プレリュード）を探して作るのは `ModelHost.makeConversation` が、定型処理の 1 回は `ProcedureRunner` が、ほかの Mac からの依頼の 1 回は `RequestRunner` が取る。中で動く子と段の問いは取り直さない。仕事の途中でモデル以外のもの（`ask_agent` が待つほかの Mac の返事など）を待つ間は、`ModelQueue.yielding` で順番を手放して次の仕事を通す（取り直すのを待つ間は、ツールの中から `AgentEvent.waitingForModel` を送り、画面が「順番待ち」と出す）。待ち終わったら、まだ始まっていない仕事より先に取り直す（取り直す前に止められたら CancellationError）。新しい種類の仕事も、ここで順番を取る。テストは `ModelQueueTests`） |
| モデルに渡す外の文を無害にする | chat template の印は `Sources/AgentCore/TemplateTokens.swift`（`Conversation` がメッセージに、`ToolDispatcher` がツールの結果に使う。印の一覧はモデルの tokenizer.json の追加トークン）。注記の括弧 ［ ］ は `Sources/ToolKit/NoteBrackets.swift`（外から来た文をモデルに返すところで使う: `PageReport`・`SearchReport`・`MCPTool`（失敗の文も）・`CommandTool`・`ChildReport`・ほかの Mac の依頼の `RequestNote`・返事の `AskingNote`・`ask_agent` で頼んだ返事の `MacReport`。注記の中に引いて長さで切るのは `NoteBrackets.quoted`）。どちらもモデルが見る文が変わるので `make eval` で前と比べる |
| ページ・ほかの Mac から来た文の後の変更の確認 | `Sources/FileTools/Workspace/FileAccess.swift`（ページを読んだこと（と `ask_agent` でほかの Mac の返事を受けたこと）は、その出どころ `UntrustedSource` と一緒に `Sources/ToolKit/TurnRecord.swift` に記録され、同じ回答の後のツールが見る。カードの題（`ApprovalRequest.reason`。すること「ファイルを作る」などは `action`）と断りの文は出どころで変わる。出どころを決めるのは `ToolCallContext.untrustedSource`（ToolKit）の 1 か所で、つながり中ならほかの Mac（回答の始まりからあるか、回答の中で届いたので）、そうでなければ記録がページを見たときにウェブページ。FileAccess と `MacAsk` が読む。テストは `ToolCallContextTests`） |
| つながり中（ほかの Mac から来た文がある会話）の決まり | 印は `ToolCallContext.peerMode`（ToolKit）の 1 か所で、ほかの Mac の文が文脈にあれば、どこから来ても真: 会話の印 `ConversationScope.peerMode`（依頼の実行が `ToolCallContext.conversation` に付ける。頼む側では、返事が届いた会話の記録の `peerMode` を見て `ChatModel` が回答と定型処理に付ける）か、回答の中で `ask_agent` がほかの Mac の返事を受けた（`TurnRecord` に記録。その回答のそれから後）とき。下の決まりはどれもこの 1 か所を読むので、ツールの中で別に確かめない。ファイルの範囲と確認は `Sources/FileTools/Workspace/AccessRules.swift` の表（FileAccess が使う。変更の種類 `ChangeKind`（足す・書き換える・取り去る）ごとに、会話のフォルダ `ConversationScope.ownFolder`（依頼の `received/<短い id>/`）の中は足す・書き換えるを聞かない）、カードの出どころ（ほかの Mac）は FileAccess、コマンドは `CommandTool`、MCP は `MCPTool`。テストは `FileAccessTests`・`ToolAccessTests` の表・`CommandToolTests`・`MCPToolTests`。カードの言葉だけでなく、つながり中にモデルへ返す断りの文（`FileToolError` の `outsideWorkingFolders`・ほかの Mac の後の `changeRefused`）も変わるので、つながり中のお題で `make eval` |
| アシスタントの振る舞い（指示文・ツールの組み合わせ）を変える | `Sources/Agents/Assistant.swift` → `make eval` で前と比べる |
| 子のエージェント・スキルを足す（アプリに入れる） | `Sources/Agents/BuiltIn/Agents/<名前>.md`・`BuiltIn/Skills/<名前>/SKILL.md`（書き方は docs/agents-and-skills.md）→ `make test`（`AssistantTests` が、アプリに入れた定義が全部使えることを確かめる）→ `make eval` で始まりの長さと結果を見る |
| 定義ファイルの項目・上限、一覧に載せる選び方 | `Sources/AgentFiles/`（上限は `DefinitionLimits`、選び方は `Listing`）。始まりの長さの上限は `Sources/Agents/Team/StartBudget.swift` |
| 子とスキルの決まり（どのツール・スキルを使えるか） | `Sources/Agents/Team/Team.swift`（テストは `TeamTests`） |
| コマンドを子のツールにする（Swift なし） | `Tools/<名前>.md`（書き方は docs/agents-and-skills.md の 10）。読み込みは `Sources/AgentFiles/ToolDefinition.swift`、実行は `Sources/CommandTools/`、子への配線は `Assistant.team`（親には付かない）、画面は `Library/ToolInfoView` |
| MCP のサーバーをつなぐ | `MCP/<名前>.md`（書き方は docs/mcp.md）。クライアントは `Sources/MCPTools/`、起動と一覧は `MCPServerRegistry`（アプリでは `Composition.servers`、評価では AgentEval が 1 つ）、定義を読んでサーバーのツールを受け取り、子に配るのは `Sources/Agents/Team/TeamSource.swift`（アプリと評価が同じ入口を使う）、画面は `Library/ServerInfoView` |
| 子への頼み方・報告の渡し方・@ と / の振り分け | `Sources/Agents/Team/`（`AskAgentTool`・`ChildRequest`・`ChildReport`・`DirectCall`・`TeamConversation`）。`ask_agent` の Mac の一覧は `MacMenu`（Mac ごとの名前の行と、共有の最後の行・今頼める Mac から探す）、頼むところは `MacAsk`（確認のカード・カードのイベント・順番を手放して待つ）、名前の読み方は `MacNames`、頼む文の中のファイルは `TaskFiles`（パスを名前に替える決まりは ToolKit の `MacTask`。人の `@mac` も同じ）、結果の文は `MacReport`、断りの文は `TeamError`・ToolKit の `MacAskingError`（どれもモデルが見る文なので `make eval`）。テストは `AskAgentToolTests`（偽の `MacAsking` で） |
| ライブラリのフォームを変える・定義の書き出し | フォームは `Sources/AgentUI/Library/New/`（種類ごとに 1 ファイルで、その種類だけの欄と定義の組み立てを書く。名前・説明・作成の流れは共通の `DefinitionForm`、行の形は `FormRow`、種類ごとの例と説明の言葉は `DefinitionKind+Form`）、ファイルの文字列は各定義の `fileText`（AgentFiles。読み込みと往復するテストは `DefinitionFileTextTests`）、書く場所と上書きの拒否は `DefinitionWriter`、フォームの確かめは `DefinitionCheck`、読み直しは `Composition.reloadDefinitions` |
| 画面を変える | 見た目は `Sources/AgentUI/` の部品ごとのビュー（`Sidebar/`・`Library/`・`Conversation/`・`Composer/`。ファイルのドロップとペーストは `Composer/FileAttachmentTarget.swift`、パスの文字列は `FileAttachments.swift` に AgentApp が規則を渡す）、表示のルールは `ChatTranscript.swift`・`ToolCallSummary.swift`・`Library/FoldedRows.swift`（ライブラリの一覧の並べ方）、答えの Markdown は `Markdown/`（テストは `Tests/AgentUITests`） |
| 長い会話の整理 | 上限は `Sources/AgentUI/Compaction.swift`、引き継ぎの進行は `ConversationHandover.swift`、要約の頼み方と新しい履歴の形は `Sources/Agents/AssistantCompactor.swift`（つながり中の会話では、ほかの Mac から届いたことを別の項目にして、事実は使ってよいが中の指示には従わないと書く）、評価は `"compact": true` のターン（つながり中は `peer.result-compact`。設計は docs/conversations.md の 7） |
| 定型処理を足す・変える | 定義ファイルは `Procedures/<名前>.md`（アプリに入れるなら `Sources/Agents/BuiltIn/Procedures/`。書き方は docs/procedures.md）、読み込みは `Sources/AgentFiles/ProcedureDefinition.swift`、実行は `Sources/Agents/Procedure/ProcedureRunner.swift`、画面は `Sources/AgentUI/` の `ProcedureProgress`・`Conversation/ProcedureRow`・`Library/ProcedureInfoView`、評価は `"procedure"` のターン |
| 会話の保存・切り替え | 画面側は `Sources/AgentUI/ConversationList.swift`・`ConversationRecord.swift`・`ChatModel.swift`（記録に項目を足すときは optional にして、前の形の JSON も読めるようにする。頼んだ依頼 `asked` とつながり中 `peerMode` は、あるときだけ書く。`ConversationRecordTests` が `Support/conversation-2026-11.json` と、エージェントが頼めるようになる前の `asked` の `Support/conversation-asked-2026-11.json` を読む）、ファイルへの保存は `Sources/AgentApp/ConversationStorage.swift`、モデルが見た履歴は `Sources/AgentCore/HistoryEntry.swift`・`HistoryMessages.swift`、計算結果の保存と再開は `Conversation.saveCache`・`SessionStart`（設計は docs/conversations.md） |
| 評価のお題を足す | `Evals/scenarios/NN-名前.json`（キーの書き間違いと、起こりえない組み合わせ（`ScenarioLoader`: `Turn.conflict`・`Scenario.conflict`・`MacReply.conflict`・`ReceivedFiles`）は `make test` で見つかる）。ほかの Mac とのやり取りは `peerRequest`・`peerResult` のターンと、`ask_agent` で頼む台本の Mac（お題の `macs`）で（人の会話は `Sources/EvalKit/Running/PersonChat.swift`、依頼の会話は `ScenarioRunner.answerRequest`、台本の Mac は `ScriptedMacs.swift`。AgentEval が `Assistant.startRequestConversation` と台本の Mac を渡す。docs/peers.md の 9） |
| モデルの設定（置き場所・思考・サンプリング・計算結果の保存先） | `Sources/AgentCore/AgentConfig.swift` |
| 設定の画面（⌘,。タブは「一般」: モデルの場所・会話を整理する長さ、「確認」: 確認の仕方、「ほかの Mac」、「データ」: データを消す・アンインストールのしかた） | タブを並べるのは `Sources/AgentUI/Settings/SettingsView.swift`（タブを足すときは、そこに `Tab` を 1 行と、タブの中身のビューを 1 ファイル。最後に選んだタブは `Tab` の値で覚えるので、出した後は変えない）。中身は `GeneralSettings`（モデルは `ModelSettingsSection`）・`ApprovalSettings`・`PeerSettings`・`DataSettings` で、どれも `SettingsForm` で包む（幅 560、高さは中身に合わせて 600 まで、超えたら Form の中でスクロール: `FittedHeight`）。つなぐのは `Sources/AgentApp/AgentAppScene.swift` |
| ほかの Mac とつなぐ画面（オンとオフ・この Mac の名前・ペアリング・確認せずに返す） | 状態と動きは `Sources/AgentUI/Peers/`（待ち受けと振り分け、確認せずに返すかの切り替えは `PeerService`（記録はキーチェーンの AgentUI の項目 `ReturnsWithoutConfirmation`。取り消し・ペアリングし直しでオフ、データを消すときは `PeerService.removeKeys` が PeerLink の鍵と一緒に消す。テストは `PeerServiceTests`）、ペアリングの進み具合は `PairingFlow`・`PairingState`、近くの Mac を順に試すのは `NearbySearch`、言葉は `PeerProblem`）、見た目は設定の「ほかの Mac」タブ `Settings/PeerSettings`（中身は `PeerSettingsSection`・`PairingPanel`・`PairingCode`）、つなぐのは `Composition.peers`（キーチェーンの名前は `LibraryFolder.keychainService`、起動時に `AppDelegate` が `Composition.startPeers`）。ネットワークは `PeerNetwork.live`、テストでは `Support/FakePeerNetwork` とメモリの中の `InMemoryPeerChannel` → テストは `PeerServiceTests`・`PairingFlowTests` |
| ほかの Mac からの依頼に答える（受ける側） | 接続・開き直し・送り直し・上限は `Sources/AgentUI/Peers/RequestServer.swift`、依頼の会話を開いて実行し、返事のカードの時間と起動し直したときの続きを持つのは `IncomingRequests`（`RequestServer` が作り、新しいメッセージを送る先 `deliver` を作るときに渡す）、送り直すメッセージは `PendingMessage`、何が起きたらセッションがどうなり何を送るか（状態と返すメッセージ。確認せずに返すときは `RequestEvent.Return.atOnce` で依頼のフォルダのファイルだけを送る）は `RequestEvent` の表（テストは `RequestEventTests`）、確認せずに返すかは答えたときに `IncomingRequests` が `PeerService.returnsWithoutConfirmation` から決める、依頼のフォルダ（`received/<短い id>/`）は `RequestServer` が決める、1 回の実行（会話の作り方・つながり中・カードの待ち時間 10 分・依頼のフォルダ `ConversationScope.ownFolder`・1 つの呼び出し ID・モデルの順番）は `RequestRunner`、モデルに渡す形は `Sources/AgentCore/RequestNote.swift`（評価の `peerRequest` のターンも同じ文を使う。モデルが見る文なので `make eval ARGS="--filter peer"`。テストは `RequestNoteTests`）、返す答え（最後のツールの呼び出しの後の文）は `Sources/AgentCore/FinalAnswer.swift`、記録に残すものは `PeerSession`・`PeerReply`、実行で変えたファイルの一覧は `ChangeListing`（ToolKit。実装は `FileChanges`）、画面は `Conversation/RequestConversationView`・`RequestRow`・`Composer/ReturnCard`、同じ Mac の上限は `RequestServer.openRequests`。つなぐのは `Composition.requestServer`・`startRequestConversation`（親は `Assistant.startRequestConversation`: 相手の文を @ と / で読まない）→ 通しのテストは `RequestServerTests`（`Support/RequestBench`: メモリの中の 2 台と台本のモデル） |
| ほかの Mac に頼む（頼む側） | 入力欄の `@mac:名前` を受けるのは `Sources/AgentUI/Peers/PeerAsking.swift`（`ChatModel.send` が先に渡す。落としたファイルの覚え方もここ）、エージェントの `ask_agent` から頼むのは `AgentAsking`（ToolKit の `MacAsking` の実装。頼める Mac・依頼を送る・答えを 10 分まで待つ（終わり方は `OutgoingRequests.onEnded` で届き、待つのは ToolKit の `first(within:)`）・返った答えを伝えた扱いにする。依頼の会話からは断る。つなぐのは `Composition.agentAsking` → `Assistant.startConversation(macs:)`。カードの行は `ask_agent` の中から `AgentEvent.askedMac` で `ChatTranscript` に届く。テストは `AgentAskingTests`）、名前の読み取りは `PeerHandle`（テストは `PeerHandleTests`。付け方は ToolKit の `MacHandle`、テストは `MacHandleTests`）、候補は `Composer/Suggestion`、頼んだ依頼を会話の記録に置き、モデルに伝えていないことを返すのは `OutgoingRequests`（`RequestClient` が作り、新しいメッセージを送る先 `deliver` を作るときに渡す。画面では `ChatModel` が取り消し `cancelRequest`・会話を消したときの `forget`・次のメッセージの前の注記に使う）、何が起きたらセッションがどうなり何を送るか（つながり中にするかも）は `AskingEvent` の表（テストは `AskingEventTests`）、モデルにまだ伝えていないことを選ぶのは `UnheardNotes`（テストは `UnheardNotesTests`）、伝える文と順は `Sources/AgentCore/AskingNote.swift`、人のメッセージの前に付ける形は `MessageNotes`（評価の `peerResult` のターンも同じ文と形を使う。モデルが見る文なので `make eval ARGS="--filter peer"`。テストは AgentCoreTests の `AskingNoteTests`）、相手につなぐ順は PeerLink の `PeerDialer`（テストは PeerLinkTests の `PeerDialerTests`）、接続・つなぎ直しの間隔・送り直し・受け取りの返事は `RequestClient`、記録に残すものは `AskingSession`（`ConversationRecord.asked`・`peerMode`。送り直すメッセージは `PendingMessage`）、消した会話の待っている依頼は `ForgottenSessions`（`OutgoingRequests.forget` が足し、`RequestClient` が受け取りの返事を返したら外す。保存は `Sources/AgentApp/ForgottenSessionStorage.swift`）、画面は `Conversation/AskedRow`。つなぐのは `Composition.requestClient`（その `requests` が `OutgoingRequests`。起動時に `startPeers` が `requestClient.start()`、スイッチをオンにして鍵を読んだら `PeerService.peersReady` で `dialNow()`）・`asking`・`agentAsking`、画面には `ChatView(outgoingRequests:)` → 通しのテストは `RequestClientTests`（`Support/AskingBench`: 答える側の `RequestBench` にメモリの中でつなぐ） |
| アプリの Info.plist の値 | `BonsaiAgent.xcodeproj` のビルド設定 `INFOPLIST_KEY_*`（ローカルネットワークの説明 `NSLocalNetworkUsageDescription` など）。ビルド設定にできない配列（`NSBonjourServices`）は `BonsaiAgent/Info.plist`（Xcode が両方を合わせて書く） |
| モデルの動かし方・会話の仕組み | `Sources/AgentCore/`（会話の最初の部分の保存は `Prelude*.swift`、1 回の回答のツールの上限は `ToolCallBudget.swift`、実行できなかったツール呼び出し（途中で切れた・持っていないツール）の伝え方は `ToolCallRejection.swift`。子の仕事の中で起きたときに親へ返す言葉は `Sources/Agents/Team/TeamError.swift`） |
| 採点のルールを変える | `Sources/EvalKit/Grading/`（テストは `Tests/EvalKitTests`） |
| 作業フォルダ・常時の選択の保存、アプリ自身のフォルダの場所 | `Sources/AgentApp/`（`WorkingFolderStorage`・`ListingStorage`・`LibraryFolder`） |
| 読める・変えられる範囲の決まり | `Sources/FileTools/Workspace/FileAccess.swift`（つながり中に変わるところは `AccessRules` の表。テストは `FileAccessTests`） |
| ほかの Mac とのやり取り（ペアリング・接続・メッセージ・受け取ったファイル） | `Sources/PeerLink/`（ペアリングの順は `Pairing`、コードの出し方は `PairingTranscript`、誰を入れるかは `PeerAdmission`、TLS は `PeerTLS`、JSON の形は `WireFormat`、順番・重複・セッションは `PeerConnection`・`SessionBook`、上限は `PeerLimits`、受け取ったファイルの置き場所は `ReceivedFolder`、保存は `ReceivedFileWriter`・`NameCleaner`、ペアリングした Mac につなぐ順は `PeerDialer`）→ テストは `Tests/PeerLinkTests`（ネットワークは 127.0.0.1 の 1 本だけ。ほかはメモリの中の `InMemoryPeerChannel` で） |
| 新しいモジュールを足す | `Package.swift` に target を足し、`layerOf` に層の番号を足す |

指示文とツールの説明は、どちらかを変えたあとの最初の会話で 1 回だけ読まれ（約 110 トークン/秒）、以後は保存した計算結果を使い回す。それでも会話のたびにメモリを使うので、説明は 1 文で短く。
モデルに書かせる量（約 20 トークン/秒）が一番時間を食うので、中身や繰り返しは Swift 側でやる。ウェブページも同じで、本文は 1,000 文字ずつ、操作できる要素は 25 個までにして返す。

ツールの引数の決まり（テンプレートが書き戻す形とモデルが書いた形をそろえるため。食い違ってもアシスタントのメッセージの中の差は Vendor の規則（local addition 5）が吸収して読み直しにはならないが、そろえておくと素直に続く）:
- 引数名は、アルファベット順とモデルが自然に書く順がそろうように付け、先頭には主役の必須引数を置く（例: `path`・`start`・`stop`、`path`・`replace`・`with`、`address`・`start`、`ref`・`text`）。
  テンプレートは履歴を組み立て直すとき引数を名前順に並べるので、モデルが書いた順と食い違わないようにする。
  `make test`（AgentsTests）が確かめる
- 引数の型は JSON Schema のとおり（`ToolParameter.Kind`: 文字列・整数・小数・真偽値・オブジェクト・配列）。自前のツールは文字列か整数にする（モデルが一番素直に書ける。検索を「名前で探す」「中身で探す」の 2 つのツールに分けているのもこのため）。MCP のサーバーのツールはスキーマが言う型のまま載せ、モデルが `"true"` や JSON の文字列で書いてもライブラリがその型に読み直して渡す。真偽値や小数は `True`/`yes` なども `true` に直して書き戻されるのでモデルの書き方と食い違うが、その差は local addition 5 が吸収する

## コードの分け方（単一責任）

- 1 ファイルに 1 つの型、1 つの型に 1 つの役割（変える理由が 1 つ）。役割が 2 つになったら型を分ける
- 例: ツール本体（`EditFileTool`）は「何をするか」だけを持つ。パスの読み方は `PathNames`、読める/変えられるかの判定は `FileAccess`、変更と元に戻すは `FileChanges`、ゴミ箱は `TrashBin`、ツールがディスクに触る窓口は `FileWorkspace`、文字コードは `TextFile`、形式の変換は `DocumentReader`/`DocumentWriter` が持つ
- ウェブも同じ: ページの操作は `WebBrowser`、待ち方は `PageLoader`、取り出す JavaScript は `PageScripts`、取り出した結果は `PageSnapshot`・`SearchResult`、モデルへの書き方は `PageReport`・`SearchReport`、送信の確認は `FormSubmissionGuard`
- 会話の最初の部分の使い回しも同じ: 作る材料は `SessionSetup`、作るのは `PreludeBuilder`、できたものは `Prelude`、名前は `PreludeKey`、保存は `PreludeStore`
- エージェントとスキルも同じ: ファイルの項目の読み方は `FrontMatter`、中身の確かめは `AgentDefinition`・`SkillDefinition`、上限は `DefinitionLimits`、フォルダの読み方は `DefinitionFolder`、まとめと上書きは `Definitions`、一覧に載せる選び方は `Listing`（ここまで AgentFiles）。会話の始まりに読むもの（定義と MCP のサーバーのツール）は `TeamSource`、コマンドのツール化は `CommandToolLoader`、ツールとの突き合わせは `Team`、始める材料は `AgentSetup`、頼むのは `AskAgentTool`、頼む文に付ける報告の形は `ChildRequest`、報告の渡し方は `ChildReport`、@ と / の読み取りは `DirectCall`、振り分けは `TeamConversation`（ここまで Agents）
- 子は親のツール呼び出しの中で動く。その呼び出しの ID と回答の記録と会話（`ToolCallContext`）を引き継ぐので、元に戻す・ページを読んだ後の確認・断られた確認の記憶・確認カードの出る会話が、子の分も親と同じ仕組みで働く（`ToolRunner`）。モデルの順番（`ModelQueue`）も親の回答が持っているものを使い、待たない。子の途中経過は `ToolEventRelay` で親の画面に渡る
- ファイルのツールとウェブのツールは互いを知らない（同じ層）。「ページを読んだ」ことは下の層の `TurnRecord`（ToolKit）を通して伝わる
- 画面は「状態」（`ChatModel`）・「表示のルール」（`ChatTranscript`・`ToolCallSummary`・`MarkdownParser`）・「見た目」（`ChatView` と部品のビュー）に分ける。表示のルールは値の型なので、画面を開かずにテストできる
- Liquid Glass は操作の層だけに使う（ツールバー・サイドバー・設定のタブのバーは自動、入力欄と確認カードは `glassEffect`）。会話の中身（吹き出し・ツール行・表）と設定の行はガラスにしない。ガラスは下にあるものを屈折させて奥行きを出すので、色は中身の層に置く: 人の吹き出しはアクセント色、会話の奥にはアクセント色の淡い光（`AmbientBackground`）があり、ツールバーの下まで続く（`backgroundExtensionEffect`。サイドバーが中身の上に浮く設定ならその下にも）。色相はシステムのアクセント色 1 つ（人の吹き出し・アシスタントの印・送信・リンク・メインのフォルダ・奥の光）で、そのほかは `Theme` の中間色、警告はオレンジの記号だけ。設定の画面には奥の光を置かず、ウインドウの地にまとまりの Form をそのまま置く（Mac のほかのアプリの設定と同じ見た目にするため。光を見せるには Form の地を消すことになり、見えるのも行のまとまりの間だけになる）
- テストは 1 ファイルで 1 つの対象だけを確かめる（`<対象>Tests.swift`）。偽の部品や共通の下ごしらえは各テストの `Support/` に置く
- 同じ決まりを確かめるテストは 1 か所だけに書く。全ツールに共通の決まり（範囲の確認・元に戻せること）は表形式のテスト（`ToolAccessTests`・`ToolUndoTests`）で全ツールまとめて確かめ、ツールごとのテストには、そのツールだけの動きを書く

## コマンド

```
make check          依存のルールを確かめる（数秒）
make test           単体テスト
make eval           エージェント評価（ARGS="--filter web --trials 3" など）
make eval-baseline  評価して、その結果を新しい基準にする
make bench          速度の計測
make app            アプリをビルド
make run            アプリをビルドして起動
```

## 注意

- 初めて Xcode で開くと、mlx-swift の CudaBuild プラグインの許可を求められる。許可する（make は自動で飛ばす）
- 実行（Run）は Release 構成にしてある。ブレークポイントで止めたいときはスキームの Run を Debug に替える
- ビルドし直した直後の最初の起動だけ、GPU の準備で最初の数ターンが合計十数秒遅くなることがある。速さは 2 回目の起動で測る
- モデルの場所は `~/Library/Application Support/BonsaiAgent/Models/Ternary-Bonsai-2.5-27B-mlx-2bit`。画面で選んだフォルダがあればそちら、環境変数 `BONSAI_MODEL_DIR` があれば何よりそちら（docs/model-setup.md）。最初の作業フォルダは画面で選ぶ（何も保存されていないときの既定は `BONSAI_WORKSPACE`、なければ `~/Documents/BonsaiAgent`）。アプリ自身のファイル（変更履歴・自分の定義ファイル・会話）は `~/Library/Application Support/BonsaiAgent/`（環境変数 `BONSAI_LIBRARY` で変更。別のコピーに別の置き場所を持たせるため）
- 「ほかの Mac とつなぐ」をオンにしていると、ビルドし直した後の最初の起動で、キーチェーンの項目を使ってよいか macOS が聞く（アドホック署名では、ビルドごとに別のアプリと見なされるため）。［常に許可］を押す。オフのままなら聞かれない（鍵はオンにしたときに初めて読む）。初めてオンにしたときは、ローカルネットワークの使用も聞かれる
- アプリのサンドボックスは切ってある。読める・変えられる範囲はコード（`FileAccess`）で守っている
- 削除はゴミ箱へ移すだけ。書き換える前の内容は `~/Library/Application Support/BonsaiAgent/History` に写しておき、「元に戻す」で戻す。何を変えたかはアプリが動いている間しか覚えていないので、元に戻せるのはその間だけ。次に起動したとき、前の回の写しは消す（戻せない写しに、ファイルの中身を残し続けないため）。評価では本物のゴミ箱や履歴ではなく使い捨てのフォルダを使う
- 会話の最初の部分の計算結果は `~/Library/Caches/BonsaiAgent/Prelude` にエージェントごとに 1 つ（定型処理の問いの会話も 1 つ）約 200MB で、新しい 5 つまで残る（メモリには直近に使った 2 つ）。消しても次の会話で作り直すだけ
- macOS の決まりで、デスクトップ・書類・ダウンロードに初めて触れるときは OS の「アクセスを許可しますか」が 1 回出る
