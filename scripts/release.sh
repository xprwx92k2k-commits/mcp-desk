#!/bin/bash
# Cuts a release: build the .app, zip it, hash it, and write the result back into the Cask formula.
#
# Usage:
#   ./scripts/release.sh 0.1.0
#   GITHUB_USER=yourname ./scripts/release.sh 0.1.0     # also rewrites the username in the cask
#
# Output: build/MCPDesk-<version>.zip
set -euo pipefail

VERSION="${1:-}"
if [ -z "$VERSION" ]; then
  echo "usage: ./scripts/release.sh <version>, e.g. ./scripts/release.sh 0.1.0" >&2
  exit 1
fi

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CASK="$ROOT/Formula/mcp-desk.rb"
ZIP_NAME="MCPDesk-$VERSION.zip"

echo "==> Building $VERSION"
VERSION="$VERSION" "$ROOT/scripts/bundle.sh"

cd "$ROOT/build"
rm -f "$ZIP_NAME"
echo "==> Packaging $ZIP_NAME"
ditto -c -k --sequesterRsrc --keepParent MCPDesk.app "$ZIP_NAME"

SHA=$(shasum -a 256 "$ZIP_NAME" | awk '{print $1}')
SIZE=$(du -h "$ZIP_NAME" | awk '{print $1}')

echo "==> Updating the cask"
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
echo "==> Done"
echo "    version  $VERSION"
echo "    sha256 $SHA"
echo "    size     $SIZE"
echo "    artifact $ROOT/build/$ZIP_NAME"
echo "    formula  $CASK"
if grep -q "YOUR_GITHUB_USERNAME" "$CASK"; then
  echo
  echo "    note: the formula still contains YOUR_GITHUB_USERNAME - replace it, or re-run with GITHUB_USER=xxx."
fi
echo
echo "    next:"
echo "      1. gh release create v$VERSION \"build/$ZIP_NAME\" --title \"v$VERSION\" --generate-notes"
echo "      2. brew install --cask ./Formula/mcp-desk.rb   # verify the cask locally"