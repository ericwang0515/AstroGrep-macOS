#!/bin/zsh
# 打包 AstroGrep.app（僅 arm64、macOS 14+、ad-hoc 簽章）
set -euo pipefail
cd "$(dirname "$0")/.."

APP_NAME="AstroGrep"
VERSION="0.1.0"
BUILD_NUMBER="1"
BUNDLE_ID="com.astrogrep.macos"

# 專案若位於 SMB 分享上，SwiftPM 與 codesign 會因 extended attributes 失敗，
# 因此編譯、組裝與簽章都在本機暫存資料夾完成，最後再複製到 dist/。
SCRATCH="${ASTROGREP_SCRATCH:-${TMPDIR:-/tmp}/AstroGrepBuild}"
STAGE="$SCRATCH/pkg/${APP_NAME}.app"

echo "▸ 編譯 release（arm64）…"
swift build -c release --arch arm64 --disable-index-store --scratch-path "$SCRATCH" >/dev/null 2>&1
BIN_DIR="$(swift build -c release --arch arm64 --disable-index-store --scratch-path "$SCRATCH" --show-bin-path)"

rm -rf "$STAGE"
mkdir -p "$STAGE/Contents/MacOS" "$STAGE/Contents/Resources"

cp "$BIN_DIR/${APP_NAME}" "$STAGE/Contents/MacOS/${APP_NAME}"
chmod 755 "$STAGE/Contents/MacOS/${APP_NAME}"

echo "▸ 產生圖示…"
ICONSET="$SCRATCH/AppIcon.iconset"
rm -rf "$ICONSET"
swift scripts/make_icon.swift "$ICONSET" >/dev/null
iconutil -c icns "$ICONSET" -o "$STAGE/Contents/Resources/AppIcon.icns"

echo "▸ 寫入 Info.plist…"
cat > "$STAGE/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key><string>zh_TW</string>
	<key>CFBundleDisplayName</key><string>${APP_NAME}</string>
	<key>CFBundleExecutable</key><string>${APP_NAME}</string>
	<key>CFBundleIconFile</key><string>AppIcon</string>
	<key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
	<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
	<key>CFBundleName</key><string>${APP_NAME}</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>${VERSION}</string>
	<key>CFBundleVersion</key><string>${BUILD_NUMBER}</string>
	<key>LSApplicationCategoryType</key><string>public.app-category.developer-tools</string>
	<key>LSArchitecturePriority</key><array><string>arm64</string></array>
	<key>LSMinimumSystemVersion</key><string>14.0</string>
	<key>NSHighResolutionCapable</key><true/>
	<key>NSPrincipalClass</key><string>NSApplication</string>
	<key>NSHumanReadableCopyright</key><string>Clean-room reimplementation of AstroGrep for macOS.</string>
</dict>
</plist>
EOF

echo "▸ Ad-hoc 簽章…"
codesign --force --sign - --timestamp=none "$STAGE" >/dev/null

echo "▸ 複製到 dist/ 並壓縮成 zip（建議解壓到本機後再執行）…"
rm -rf "dist/${APP_NAME}.app"
rm -f "dist/${APP_NAME}-${VERSION}-arm64.zip"
mkdir -p dist
cp -R "$STAGE" "dist/${APP_NAME}.app"
ditto -c -k --keepParent --norsrc "$STAGE" "dist/${APP_NAME}-${VERSION}-arm64.zip"

echo "✓ 完成：dist/${APP_NAME}.app、dist/${APP_NAME}-${VERSION}-arm64.zip（arm64）"
