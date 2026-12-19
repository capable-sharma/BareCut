#!/bin/bash
# Double-click me. I turn the code into the BareCut app and open it.
cd "$(dirname "$0")" || exit 1
HERE="$PWD"; LOG="$HERE/build.log"; APPLOG="$HOME/Library/Logs/BareCut.log"
: > "$LOG"
say() { echo "$1" | tee -a "$LOG"; }
say "BareCut build, $(date '+%d %b %H:%M:%S')"
say "macOS $(sw_vers -productVersion), $(uname -m)"
if ! xcode-select -p >/dev/null 2>&1; then
  say "Apple's free tools are missing. Click Install in the window that opens, wait for it to finish, then double-click this file again."
  xcode-select --install; exit 1
fi
say "$(xcrun swiftc --version 2>&1 | head -1)"
say "SDK $(xcrun --show-sdk-version 2>&1)"
WORK="$HOME/Library/Caches/BareCutBuild"; APP="$WORK/BareCut.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
say "Building. This takes about a minute the first time..."
if ! xcrun swiftc -O -swift-version 5 -module-name BareCut -target "$(uname -m)-apple-macos14.0" Sources/*.swift -o "$APP/Contents/MacOS/BareCut" >> "$LOG" 2>&1; then
  say ""; say "BUILD FAILED. Nothing on your Mac was changed. Go back to Claude and say: build failed."
  exit 1
fi
cp Info.plist "$APP/Contents/Info.plist"
cp AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
xattr -cr "$APP"
# Signed for this Mac only. The fixed name lets macOS remember your permission after each new build.
codesign --force --sign - --identifier app.barecut.mac -r='designated => identifier "app.barecut.mac"' "$APP" >> "$LOG" 2>&1 || { say "SIGNING FAILED. Tell Claude: signing failed."; exit 1; }
pkill -x BareCut
sleep 1
# The app used to be called "Bare Cut". Remove that old copy, so there is only one.
rm -rf "$HOME/Applications/Bare Cut.app" "$WORK/Bare Cut.app"
# The normal Applications folder, next to every other app. If this Mac does not allow that, your own Applications folder.
PLACE="/Applications/BareCut.app"
if ditto "$APP" "$PLACE" >> "$LOG" 2>&1; then
  rm -rf "$HOME/Applications/BareCut.app"
else
  PLACE="$HOME/Applications/BareCut.app"; mkdir -p "$HOME/Applications"
  ditto "$APP" "$PLACE" >> "$LOG" 2>&1 || { say "COPY FAILED. Tell Claude: copy failed."; exit 1; }
fi
open "$PLACE"
say "BUILD OK. BareCut is open and saved here: $PLACE"
echo
echo "You can close this window now. BareCut keeps working without it."
# While BareCut is open, quietly copy its notes here, so Claude can read them if something goes wrong.
sleep 2
nohup bash -c 'while pgrep -x BareCut >/dev/null; do cp "$0" "$1" 2>/dev/null; sleep 4; done; cp "$0" "$1" 2>/dev/null' "$APPLOG" "$HERE/app.log" >/dev/null 2>&1 &
disown
exit 0
