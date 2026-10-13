# Bonsai Agent

Mac で Bonsai 2 27B を動かすエージェントのアプリ。

```
App/        アプリ（Bonsai Agent）。説明は App/README.md
Makefile    ふだんのコマンド（make check・test・eval・bench・app・run）。このフォルダで打つ
```

- モデル（8.6 GB）はリポジトリに入れない。置き場所は `~/Library/Application Support/BonsaiAgent/Models/`（App/docs/model-setup.md）。ないときはアプリの画面がダウンロードかコピーを案内する
- 職場ごとの中身（業務の決まり・様式・定義）はリポジトリに入れない。アプリの置き場所と作業フォルダに置く
