#!/bin/bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP_BIN="$(mktemp -t srtquicklook-tests)"
trap 'rm -f "$TMP_BIN"' EXIT

xcrun swiftc \
  -parse-as-library \
  "$PROJECT_ROOT/SRTQuickLook/Shared/SubtitleL10n.swift" \
  "$PROJECT_ROOT/SRTQuickLook/Shared/SubtitleModels.swift" \
  "$PROJECT_ROOT/SRTQuickLook/Shared/EncodingDetector.swift" \
  "$PROJECT_ROOT/SRTQuickLook/Shared/SubtitleParser.swift" \
  "$PROJECT_ROOT/Tests/SubtitleCoreTests.swift" \
  -o "$TMP_BIN"

"$TMP_BIN"
