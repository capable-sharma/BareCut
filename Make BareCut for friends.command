#!/bin/bash
# Double-click me. I make one file that you can send to friends: BareCut.dmg
cd "$(dirname "$0")" || exit 1
LOG="$PWD/friends.log"; : > "$LOG"
. ./tools.sh
OUT="$PWD/BareCut.dmg"; WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
APP="$WORK/BareCut.app"
need_tools; mkdir -p "$CACHE"; get_sparkle
say "Making BareCut $(version) for friends, $(date '+%d %b %H:%M:%S'). This takes about two minutes."
compile "$WORK/program" arm64 x86_64 || stop "FAILED. Tell Claude: friends build failed."
bundle "$APP" "$WORK/program" || stop "FAILED while packing. Tell Claude."
set_updates "$APP" "$SITE" "$KEY" || stop "FAILED. Tell Claude: update settings failed."
sign "$APP" || stop "SIGNING FAILED. Tell Claude."
make_dmg "$APP" "$OUT" || stop "FAILED while packing. Tell Claude."
say "Chips inside: $(lipo -archs "$APP/Contents/MacOS/BareCut")"
say "Size: $(du -h "$OUT" | cut -f1 | tr -d ' ')"
[ -n "$SITE" ] && [ -n "$KEY" ] || say "Careful: this copy cannot update itself, because the website is not set up yet."
say "DONE. Send this file to your friends: $OUT"
open -R "$OUT"
exit 0
