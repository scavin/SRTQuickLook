#!/bin/bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_ROOT="$PROJECT_ROOT/build/Release"
DIST_DIR="$PROJECT_ROOT/dist"
MODULE_CACHE="$PROJECT_ROOT/build/ModuleCache"

APP_NAME="SRTQuickLook"
EXT_NAME="SRTQuickLookPreview"
APP_BUNDLE="$BUILD_ROOT/$APP_NAME.app"
EXT_BUNDLE="$APP_BUNDLE/Contents/PlugIns/$EXT_NAME.appex"
VERSION="${VERSION:-1.2.0}"
MIN_MACOS="14.0"

rm -rf "$BUILD_ROOT" "$MODULE_CACHE"
mkdir -p \
  "$APP_BUNDLE/Contents/MacOS" \
  "$APP_BUNDLE/Contents/Resources" \
  "$EXT_BUNDLE/Contents/MacOS" \
  "$MODULE_CACHE" \
  "$DIST_DIR"

# Generate native AppIcon.icns for Finder and System Settings -> Quick Look
xcrun swift "$PROJECT_ROOT/scripts/generate-icon.swift" "$BUILD_ROOT"
mv "$BUILD_ROOT/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"

render_plist() {
  local src="$1"
  local dst="$2"
  local exec_name="$3"
  local bundle_id="$4"
  local prod_name="$5"
  local pkg_type="$6"
  local module_name="$7"

  sed \
    -e "s/\$(DEVELOPMENT_LANGUAGE)/en/g" \
    -e "s/\$(EXECUTABLE_NAME)/$exec_name/g" \
    -e "s/\$(PRODUCT_BUNDLE_IDENTIFIER)/$bundle_id/g" \
    -e "s/\$(PRODUCT_NAME)/$prod_name/g" \
    -e "s/\$(PRODUCT_BUNDLE_PACKAGE_TYPE)/$pkg_type/g" \
    -e "s/\$(MARKETING_VERSION)/$VERSION/g" \
    -e "s/\$(CURRENT_PROJECT_VERSION)/4/g" \
    -e "s/\$(MACOSX_DEPLOYMENT_TARGET)/$MIN_MACOS/g" \
    -e "s/\$(PRODUCT_MODULE_NAME)/$module_name/g" \
    "$src" > "$dst"

  plutil -convert binary1 "$dst"
}

render_plist \
  "$PROJECT_ROOT/SRTQuickLook/App/Info.plist" \
  "$APP_BUNDLE/Contents/Info.plist" \
  "$APP_NAME" \
  "com.scavin.SRTQuickLook" \
  "$APP_NAME" \
  "APPL" \
  "$APP_NAME"

render_plist \
  "$PROJECT_ROOT/SRTQuickLook/PreviewExtension/Info.plist" \
  "$EXT_BUNDLE/Contents/Info.plist" \
  "$EXT_NAME" \
  "com.scavin.SRTQuickLook.PreviewExtension" \
  "$EXT_NAME" \
  "XPC!" \
  "$EXT_NAME"

compile_host() {
  local arch="$1"
  xcrun swiftc \
    -module-cache-path "$MODULE_CACHE" \
    -target "$arch-apple-macos$MIN_MACOS" \
    -Osize -wmo \
    -Xfrontend -disable-reflection-metadata \
    -parse-as-library \
    "$PROJECT_ROOT/SRTQuickLook/App/ExtensionRegistrar.swift" \
    "$PROJECT_ROOT/SRTQuickLook/App/SRTQuickLookApp.swift" \
    -framework AppKit \
    -framework Foundation \
    -Xlinker -dead_strip \
    -o "$BUILD_ROOT/host-$arch"
  strip -u -r "$BUILD_ROOT/host-$arch"
}

compile_extension() {
  local arch="$1"
  xcrun swiftc \
    -module-cache-path "$MODULE_CACHE" \
    -target "$arch-apple-macos$MIN_MACOS" \
    -Osize -wmo \
    -Xfrontend -disable-reflection-metadata \
    -module-name "$EXT_NAME" \
    -parse-as-library \
    -application-extension \
    -emit-executable \
    "$PROJECT_ROOT/SRTQuickLook/Shared/SubtitleL10n.swift" \
    "$PROJECT_ROOT/SRTQuickLook/Shared/SubtitleModels.swift" \
    "$PROJECT_ROOT/SRTQuickLook/Shared/EncodingDetector.swift" \
    "$PROJECT_ROOT/SRTQuickLook/Shared/SubtitleParser.swift" \
    "$PROJECT_ROOT/SRTQuickLook/PreviewExtension/PreviewProvider.swift" \
    "$PROJECT_ROOT/SRTQuickLook/PreviewExtension/SubtitlePreviewView.swift" \
    -framework AppKit \
    -framework QuickLookUI \
    -framework UniformTypeIdentifiers \
    -Xlinker -e \
    -Xlinker _NSExtensionMain \
    -Xlinker -dead_strip \
    -o "$BUILD_ROOT/ext-$arch"
  strip -u -r "$BUILD_ROOT/ext-$arch"
}

for arch in arm64 x86_64; do
  compile_host "$arch"
  compile_extension "$arch"
done

xcrun lipo -create \
  "$BUILD_ROOT/host-arm64" \
  "$BUILD_ROOT/host-x86_64" \
  -output "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

xcrun lipo -create \
  "$BUILD_ROOT/ext-arm64" \
  "$BUILD_ROOT/ext-x86_64" \
  -output "$EXT_BUNDLE/Contents/MacOS/$EXT_NAME"

rm -f "$BUILD_ROOT"/host-* "$BUILD_ROOT"/ext-*
rm -rf "$MODULE_CACHE"

codesign --force --sign - \
  --entitlements "$PROJECT_ROOT/SRTQuickLook/PreviewExtension/PreviewExtension.entitlements" \
  "$EXT_BUNDLE"

codesign --force --sign - \
  --entitlements "$PROJECT_ROOT/SRTQuickLook/App/SRTQuickLook.entitlements" \
  "$APP_BUNDLE"

rm -f "$DIST_DIR/SRTQuickLook.zip"
(cd "$BUILD_ROOT" && zip -9 -q -r -y "$DIST_DIR/SRTQuickLook.zip" "$APP_NAME.app")

echo "Built Universal App: $APP_BUNDLE"
echo "Packaged Archive:    $DIST_DIR/SRTQuickLook.zip"
ls -lh "$DIST_DIR/SRTQuickLook.zip"
