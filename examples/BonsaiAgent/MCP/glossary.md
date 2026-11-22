---
name: glossary
description: 社内の用語集を引くサーバー
command: /usr/bin/python3 "~/Library/Application Support/BonsaiAgent/MCP/glossary_server.py"
confirm: no
---
stdio の MCP サーバー（glossary_server.py。Python の標準ライブラリだけ）。
ツールは lookup と search の 2 つで、どちらも読むだけ（readOnlyHint）。
子のエージェントからは glossary-lookup・glossary-search の名前で使う。
