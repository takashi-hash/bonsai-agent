---
name: line-count
description: ファイルの行数を数える
command: /usr/bin/wc -l {path}
parameters:
  path: 数えるファイルのパス（作業フォルダからの相対か ~/ から）
confirm: no
timeout: 30
---
コマンドのツール。シェルを通さないので、{path} はそのまま 1 つの引数として wc に渡る。
読むだけのコマンドなので confirm: no。書き換えるコマンドなら確認を残す。
