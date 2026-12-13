#!/bin/sh
# 测试用的假 MCP server：逐行读 JSON-RPC，按 method 回固定响应。
# 依赖：只有 /bin/sh 和 sed，不引入 python/node，保证 CI 上可用。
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
    # 注意：JSON 键顺序不固定，匹配只看 name 字段，不依赖 method 在前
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
      : # 永不响应，用于测超时（超时用例单独跑，耗时 20s，默认跳过）
      ;;
    *)
      : # notifications/initialized 等无需回应的消息
      ;;
  esac
done