#!/bin/bash
# 把 SPM 产出的可执行文件打包成 .app，方便本地运行与截图。
# 用法：./scripts/bundle.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="MCPDesk"
VERSION="${VERSION:-0.1.0}"
BUILD_DIR="$ROOT/build"
APP="$BUILD_DIR/$APP_NAME.app"

echo "==> Building release binary"
cd "$ROOT"
swift build -c release

BIN="$ROOT/.build/release/$APP_NAME"
if [ ! -f "$BIN" ]; then
  echo "找不到可执行文件：$BIN" >&2
  exit 1
fi

echo "==> Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$APP_NAME"

sed "s/__VERSION__/$VERSION/" > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>MCP Desk</string>
    <key>CFBundleDisplayName</key>
    <string>MCP Desk</string>
    <key>CFBundleIdentifier</key>
    <string>dev.mcpdesk.app</string>
    <key>CFBundleExecutable</key>
    <string>MCPDesk</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>__VERSION__</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>15.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
PLIST

# 本地开发用临时签名，避免 Gatekeeper 拦截
codesign --force --deep --sign - "$APP" 2>/dev/null || echo "（跳过签名，可忽略）"

echo "==> Done: $APP"
echo "    运行：open \"$APP\""