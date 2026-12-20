#!/bin/bash
# Double-click me. I turn the code into the BareCut app and open it.
cd "$(dirname "$0")" || exit 1
LOG="$PWD/build.log"; : > "$LOG"
. ./tools.sh
say "BareCut build, $(date '+%d %b %H:%M:%S')"
say "macOS $(sw_vers -productVersion), $(uname -m)"
need_tools
say "$(xcrun swiftc --version 2>&1 | head -1)"
say "SDK $(xcrun --show-sdk-version 2>&1)"
APP="$CACHE/BareCut.app"; mkdir -p "$CACHE"
get_sparkle
say "This takes about a minute the first time."
compile "$CACHE/program" "$(uname -m)" || stop "BUILD FAILED. Nothing on your Mac was changed. Go back to Claude and say: build failed."
bundle "$APP" "$CACHE/program" || stop "BUILD FAILED while packing. Tell Claude: packing failed."
set_updates "$APP" "$SITE" "$KEY" || stop "BUILD FAILED. Tell Claude: update settings failed."
sign "$APP" || stop "SIGNING FAILED. Tell Claude: signing failed."
install_app "$APP"
open "$PLACE"
[ -n "$SITE" ] && [ -n "$KEY" ] || say "Updates are off in this copy, because the website is not set up yet."
say "BUILD OK. BareCut $(version) is open and saved here: $PLACE"
echo
echo "You can close this window now. BareCut keeps working without it."
sleep 2
copy_log
exit 0
