#!/bin/bash
set -euo pipefail

INSTALL_DIR="${INSTALL_DIR:-$HOME/Applications}"
TARGET_APP="$INSTALL_DIR/SRTQuickLook.app"

if [[ -x "$TARGET_APP/Contents/MacOS/SRTQuickLook" ]]; then
  "$TARGET_APP/Contents/MacOS/SRTQuickLook" unregister || true
fi

rm -rf "$TARGET_APP"
echo "Uninstalled: $TARGET_APP"
