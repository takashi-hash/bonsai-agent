# Bonsai Agent

Mac で Bonsai 2 27B を動かすエージェントのアプリ。

```
App/        アプリ（Bonsai Agent）。説明は App/README.md
models/     モデルの重み（リポジトリの外。App/AgentKit/Sources/AgentCore/AgentConfig.swift が読む）
Makefile    ふだんのコマンド（make check・test・eval・bench・app・run）。このフォルダで打つ
```

- 職場ごとの中身（業務の決まり・様式・定義）はリポジトリに入れない。アプリの置き場所と作業フォルダに置く
