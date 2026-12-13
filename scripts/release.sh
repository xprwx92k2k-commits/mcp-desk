#!/bin/bash
# 出发布包：构建 .app → 打 zip → 算 sha256 → 回填 Cask 公式。
#
# 用法：
#   ./scripts/release.sh 0.1.0
#   GITHUB_USER=yourname ./scripts/release.sh 0.1.0     # 同时替换公式里的用户名
#
# 产物：build/MCPDesk-<版本>.zip
set -euo pipefail

VERSION="${1:-}"
if [ -z "$VERSION" ]; then
  echo "用法：./scripts/release.sh <版本号>，例如 ./scripts/release.sh 0.1.0" >&2
  exit 1
fi

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CASK="$ROOT/Formula/mcp-desk.rb"
ZIP_NAME="MCPDesk-$VERSION.zip"

echo "==> 构建 $VERSION"
VERSION="$VERSION" "$ROOT/scripts/bundle.sh"

cd "$ROOT/build"
rm -f "$ZIP_NAME"
echo "==> 打包 $ZIP_NAME"
ditto -c -k --sequesterRsrc --keepParent MCPDesk.app "$ZIP_NAME"

SHA=$(shasum -a 256 "$ZIP_NAME" | awk '{print $1}')
SIZE=$(du -h "$ZIP_NAME" | awk '{print $1}')

echo "==> 回填公式"
python3 - "$CASK" "$VERSION" "$SHA" "${GITHUB_USER:-}" <<'PY'
import re
import sys

path, version, sha, user = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
text = open(path, encoding="utf-8").read()
text = re.sub(r'version "[^"]*"', f'version "{version}"', text, count=1)
text = re.sub(r'sha256 "[^"]*"', f'sha256 "{sha}"', text, count=1)
if user:
    text = text.replace("YOUR_GITHUB_USERNAME", user)
open(path, "w", encoding="utf-8").write(text)
PY

echo
echo "==> 完成"
echo "    版本   $VERSION"
echo "    sha256 $SHA"
echo "    体积   $SIZE"
echo "    产物   $ROOT/build/$ZIP_NAME"
echo "    公式   $CASK"
if grep -q "YOUR_GITHUB_USERNAME" "$CASK"; then
  echo
  echo "    提醒：公式里还有 YOUR_GITHUB_USERNAME，发布前替换，或带 GITHUB_USER=xxx 重跑本脚本。"
fi
echo
echo "    下一步："
echo "      1. gh release create v$VERSION \"build/$ZIP_NAME\" --title \"v$VERSION\" --generate-notes"
echo "      2. brew install --cask ./Formula/mcp-desk.rb   # 本地验证公式"