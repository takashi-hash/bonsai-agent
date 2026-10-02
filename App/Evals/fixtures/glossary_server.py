#!/usr/bin/env python3
"""A tiny MCP server for the evals: two read-only tools, `lookup` (expands an abbreviation) and
`search` (finds entries by a part of a term or, with `exact`, by the whole term; its arguments use a
boolean given as `anyOf` with null and an integer, as pydantic-based servers declare them).
JSON-RPC 2.0, one message per line on stdin/stdout (the stdio transport), standard library only."""
import json
import sys

GLOSSARY = {"HRL": "北陸物流株式会社", "WH2": "第二倉庫", "QC": "品質管理課", "QCD": "品質・原価・納期"}

TOOLS = [
    {
        "name": "lookup",
        "description": "略語や用語の正式名称を用語集から引く",
        "inputSchema": {
            "type": "object",
            "properties": {"term": {"type": "string", "description": "調べる略語や用語"}},
            "required": ["term"],
        },
        "annotations": {"readOnlyHint": True},
    },
    {
        "name": "search",
        "description": "用語集を語で探す。exact が true なら略語と完全に一致するものだけ",
        "inputSchema": {
            "type": "object",
            "properties": {
                "query": {"type": "string", "description": "探す語"},
                "exact": {"anyOf": [{"type": "boolean"}, {"type": "null"}], "default": None, "description": "true なら完全一致だけ"},
                "limit": {"type": "integer", "description": "返す件数の上限", "default": 5},
            },
            "required": ["query"],
        },
        "annotations": {"readOnlyHint": True},
    },
]


def reply(request_id, result=None, error=None):
    message = {"jsonrpc": "2.0", "id": request_id}
    if error is not None:
        message["error"] = error
    else:
        message["result"] = result
    sys.stdout.write(json.dumps(message, ensure_ascii=False) + "\n")
    sys.stdout.flush()


def search(arguments):
    query = str(arguments.get("query", "")).strip()
    exact = arguments.get("exact") is True
    limit = int(arguments.get("limit") or 5)
    if exact:
        found = [(term, meaning) for term, meaning in GLOSSARY.items() if term == query.upper()]
    else:
        found = [(term, meaning) for term, meaning in GLOSSARY.items() if query.upper() in term or query in meaning]
    if not found:
        return {"content": [{"type": "text", "text": query + " に合う用語はありません"}], "isError": False}
    lines = [term + ": " + meaning for term, meaning in found[:limit]]
    return {"content": [{"type": "text", "text": "\n".join(lines)}], "isError": False}


def call(name, arguments):
    if name == "search":
        return search(arguments)
    if name != "lookup":
        return {"content": [{"type": "text", "text": "no such tool: " + name}], "isError": True}
    term = str(arguments.get("term", "")).strip()
    meaning = GLOSSARY.get(term.upper())
    if meaning is None:
        return {"content": [{"type": "text", "text": term + " は用語集にありません"}], "isError": False}
    return {"content": [{"type": "text", "text": term + ": " + meaning}], "isError": False}


for line in sys.stdin:
    line = line.strip()
    if not line:
        continue
    request = json.loads(line)
    method = request.get("method")
    request_id = request.get("id")
    if method == "initialize":
        reply(request_id, {
            "protocolVersion": request.get("params", {}).get("protocolVersion", "2025-06-18"),
            "capabilities": {"tools": {}},
            "serverInfo": {"name": "glossary", "version": "1"},
        })
    elif method == "tools/list":
        reply(request_id, {"tools": TOOLS})
    elif method == "tools/call":
        params = request.get("params", {})
        reply(request_id, call(params.get("name"), params.get("arguments", {})))
    elif method == "ping":
        reply(request_id, {})
    elif request_id is not None:
        reply(request_id, error={"code": -32601, "message": "unknown method: " + str(method)})
