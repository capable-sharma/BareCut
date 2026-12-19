#!/bin/bash
# Double-click me. I make one file that you can send to friends: BareCut.dmg
cd "$(dirname "$0")" || exit 1
HERE="$PWD"; LOG="$HERE/friends.log"
: > "$LOG"
say() { echo "$1" | tee -a "$LOG"; }
VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Info.plist)"
OUT="$HERE/BareCut.dmg"
WORK="$(mktemp -d)"; BOX="$WORK/box"; APP="$BOX/BareCut.app"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
say "Making BareCut $VERSION for friends, $(date '+%d %b %H:%M:%S'). This takes about two minutes."
for CHIP in arm64 x86_64; do
  say "Building for $CHIP..."
  xcrun swiftc -O -swift-version 5 -module-name BareCut -target "$CHIP-apple-macos14.0" Sources/*.swift -o "$WORK/BareCut-$CHIP" >> "$LOG" 2>&1 \
    || { say "FAILED for $CHIP. Tell Claude: friends build failed."; exit 1; }
done
lipo -create "$WORK/BareCut-arm64" "$WORK/BareCut-x86_64" -output "$APP/Contents/MacOS/BareCut" >> "$LOG" 2>&1 || { say "FAILED while joining. Tell Claude."; exit 1; }
cp Info.plist "$APP/Contents/Info.plist"
cp AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
xattr -cr "$APP"
codesign --force --sign - --identifier app.barecut.mac -r='designated => identifier "app.barecut.mac"' "$APP" >> "$LOG" 2>&1 || { say "SIGNING FAILED. Tell Claude."; exit 1; }
codesign --verify --strict --verbose=2 "$APP" >> "$LOG" 2>&1 || { say "SIGNATURE CHECK FAILED. Tell Claude."; exit 1; }
ln -s /Applications "$BOX/Applications"
cp "How to open BareCut.txt" "$BOX/How to open BareCut.txt"
hdiutil create -volname "BareCut" -srcfolder "$BOX" -ov -format UDZO "$OUT" >> "$LOG" 2>&1 || { say "FAILED while packing. Tell Claude."; exit 1; }
say "Chips inside: $(lipo -archs "$APP/Contents/MacOS/BareCut")"
say "Size: $(du -h "$OUT" | cut -f1 | tr -d ' ')"
say "DONE. Send this file to your friends: $OUT"
open -R "$OUT"
exit 0
