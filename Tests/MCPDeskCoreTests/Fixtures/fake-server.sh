#!/bin/sh
# Fake MCP server for tests: reads JSON-RPC line by line and answers by method.
# Dependencies: only /bin/sh and sed, no python/node, so it runs on any CI image.
while IFS= read -r line; do
  case "$line" in
    *'"method":"initialize"'*)
      id=$(printf '%s' "$line" | sed -n 's/.*"id":\([0-9][0-9]*\).*/\1/p')
      printf '{"jsonrpc":"2.0","id":%s,"result":{"protocolVersion":"2025-06-18","serverInfo":{"name":"fake-server","version":"1.0.0"},"capabilities":{"tools":{}}}}\n' "$id"
      ;;
    *'"method":"tools/list"'*)
      id=$(printf '%s' "$line" | sed -n 's/.*"id":\([0-9][0-9]*\).*/\1/p')
      case "$line" in
        *'"cursor":"page2"'*)
          printf '{"jsonrpc":"2.0","id":%s,"result":{"tools":[{"name":"second_tool","description":"The second page tool"}]}}\n' "$id"
          ;;
        *)
          printf '{"jsonrpc":"2.0","id":%s,"result":{"tools":[{"name":"read_file","description":"Read a file from disk","inputSchema":{"type":"object","properties":{"path":{"type":"string","description":"Absolute path"},"limit":{"type":"integer","description":"Max bytes"},"encoding":{"type":"string","description":"Text encoding"}},"required":["path"]}}],"nextCursor":"page2"}}\n' "$id"
          ;;
      esac
      ;;
    # Note: JSON key order is not stable, so match on the name field only and never on method coming first
    *'"name":"boom"'*)
      id=$(printf '%s' "$line" | sed -n 's/.*"id":\([0-9][0-9]*\).*/\1/p')
      printf '{"jsonrpc":"2.0","id":%s,"error":{"code":-32601,"message":"method not found"}}\n' "$id"
      ;;
    *'"method":"tools/call"'*)
      id=$(printf '%s' "$line" | sed -n 's/.*"id":\([0-9][0-9]*\).*/\1/p')
      printf '{"jsonrpc":"2.0","id":%s,"result":{"content":[{"type":"text","text":"ok"}]}}\n' "$id"
      ;;
    *'"method":"boom"'*)
      id=$(printf '%s' "$line" | sed -n 's/.*"id":\([0-9][0-9]*\).*/\1/p')
      printf '{"jsonrpc":"2.0","id":%s,"error":{"code":-32601,"message":"method not found"}}\n' "$id"
      ;;
    *'"method":"silent"'*)
      : # never responds — used for the timeout case (runs alone, takes 20s, skipped by default)
      ;;
    *)
      : # notifications/initialized and friends need no reply
      ;;
  esac
done