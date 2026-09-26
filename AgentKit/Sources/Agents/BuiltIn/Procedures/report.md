---
name: report
description: フォルダの文書を要約して報告書を作る
inputs:
  folder: notes
  output: 報告-{年月}.md
---
1. 集める: {folder}/*.md
2. 各ファイルに頼む: 要点を 3 行で
3. まとめる: 一つの報告にまとめる。見出しは「要点」と「詳細」
4. 書き出す: {output}
5. 検査する: 「要点」がある
