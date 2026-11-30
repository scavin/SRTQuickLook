#!/bin/bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SOURCE_APP="$PROJECT_ROOT/build/Release/SRTQuickLook.app"
INSTALL_DIR="${INSTALL_DIR:-$HOME/Applications}"
TARGET_APP="$INSTALL_DIR/SRTQuickLook.app"

if [[ ! -d "$SOURCE_APP" ]]; then
  echo "Release bundle not found. Building first..."
  "$PROJECT_ROOT/scripts/build-release.sh"
fi

mkdir -p "$INSTALL_DIR"
killall SRTQuickLookPreview 2>/dev/null || true
rm -rf "$TARGET_APP"
ditto "$SOURCE_APP" "$TARGET_APP"
xattr -dr com.apple.quarantine "$TARGET_APP" 2>/dev/null || true

"$TARGET_APP/Contents/MacOS/SRTQuickLook" register
"$TARGET_APP/Contents/MacOS/SRTQuickLook" status

echo ""
echo "Installed to: $TARGET_APP"
echo "Select any .srt, .vtt, .ass, .ssa, .smi, .lrc, .sub, or .sbv file in Finder and press Space!"
