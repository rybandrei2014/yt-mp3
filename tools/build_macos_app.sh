#!/bin/bash
# Build dist/yt-mp3.app + versioned zip from a fresh PyInstaller build, mirroring
# the macOS leg of .github/workflows/release.yml (plus the thin .app wrapper,
# same pattern as Content Studio.app: launcher -> Terminal -> onedir binary).
#
# usage: tools/build_macos_app.sh <version>          e.g. tools/build_macos_app.sh 0.6.0
# install: ditto dist/yt-mp3.app /Applications/yt-mp3.app
#
# NOTE: no config.json is bundled on purpose - the installed app reads the
# per-user file ~/Library/Application Support/yt-mp3/config.json, which
# survives reinstalls. A config.json next to the onedir binary (portable zip)
# still works as a per-install override.
set -euo pipefail
cd "$(dirname "$0")/.."
VER="${1:?usage: build_macos_app.sh <version> (no v-prefix, e.g. 0.6.0)}"
[ "$(uname -s)" = "Darwin" ] || { echo "macOS only"; exit 1; }
for b in ffmpeg ffprobe qjs; do
    [ -x "bin/$b" ] || { echo "bin/$b missing - see release.yml step 'Download ffmpeg + qjs (macos)'"; exit 1; }
done
PYI="${PYI:-.venv/bin/pyinstaller}"

PYINSTALLER_CONFIG_DIR="${PYINSTALLER_CONFIG_DIR:-$PWD/.pyi-cache}" "$PYI" --noconfirm yt-mp3.spec

rm -rf dist/yt-mp3/bin dist/yt-mp3/downloads dist/yt-mp3/config.json dist/yt-mp3.app icon.iconset AppIcon.icns
cp -R bin dist/yt-mp3/bin

# icon.icns from static/icon.png (same recipe as CI)
mkdir -p icon.iconset
sips -z 16 16     static/icon.png --out icon.iconset/icon_16x16.png      > /dev/null
sips -z 32 32     static/icon.png --out icon.iconset/icon_16x16@2x.png   > /dev/null
sips -z 128 128   static/icon.png --out icon.iconset/icon_128x128.png    > /dev/null
sips -z 256 256   static/icon.png --out icon.iconset/icon_128x128@2x.png > /dev/null
sips -z 256 256   static/icon.png --out icon.iconset/icon_256x256.png    > /dev/null
sips -z 512 512   static/icon.png --out icon.iconset/icon_256x256@2x.png > /dev/null
sips -z 512 512   static/icon.png --out icon.iconset/icon_512x512.png    > /dev/null
cp static/icon.png icon.iconset/icon_512x512@2x.png
iconutil -c icns icon.iconset -o AppIcon.icns

APP="dist/yt-mp3.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDisplayName</key><string>yt-mp3</string>
    <key>CFBundleExecutable</key><string>yt-mp3</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleIdentifier</key><string>com.rybandrei.yt-mp3</string>
    <key>CFBundleName</key><string>yt-mp3</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$VER</string>
    <key>CFBundleVersion</key><string>$VER</string>
    <key>LSMinimumSystemVersion</key><string>12.0</string>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
cat > "$APP/Contents/MacOS/yt-mp3" <<'LAUNCHER'
#!/bin/bash
set -euo pipefail
bin="$(cd "$(dirname "$0")/../Resources/app" && pwd)/yt-mp3"
osascript -e "tell application \"Terminal\"
  activate
  do script \"'$bin'\"
end tell"
LAUNCHER
chmod +x "$APP/Contents/MacOS/yt-mp3"
cp AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp -R dist/yt-mp3 "$APP/Contents/Resources/app"
codesign --force --sign - "$APP"
rm -rf icon.iconset AppIcon.icns

ZIP="dist/yt-mp3-v$VER-macos-arm64.zip"
rm -f "$ZIP"
(cd dist && ditto -c -k --sequesterRsrc "yt-mp3.app" "$(basename "$ZIP")")
echo "done: $APP  +  $ZIP"
echo "install: ditto dist/yt-mp3.app /Applications/yt-mp3.app"
