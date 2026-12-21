#!/bin/bash
# Double-click me. I put a pretend old BareCut on this Mac, so you can watch it update itself to the real new one.
# Everything stays on this Mac. The key used here is made for this test and thrown away.
cd "$(dirname "$0")" || exit 1
LOG="$PWD/update-test.log"; : > "$LOG"
. ./tools.sh
PORT=8765; HOST="http://localhost:$PORT"
say "BareCut update test, $(date '+%d %b %H:%M:%S')"
need_tools; mkdir -p "$CACHE"; get_sparkle
WORK="$(mktemp -d)"; SERVER=""
trap '[ -n "$SERVER" ] && kill "$SERVER" 2>/dev/null; rm -rf "$WORK"' EXIT
mkdir -p "$WORK/web/updates" "$WORK/new" "$WORK/old"
V="$(version)"; B="$(build_number)"

say "This takes about a minute."
compile "$WORK/program" "$(uname -m)" || stop "FAILED. Nothing on your Mac was changed. Tell Claude: update test build failed."

cat > "$WORK/key.swift" <<'SWIFT'
import CryptoKit
import Foundation
let key = Curve25519.Signing.PrivateKey()
try key.rawRepresentation.base64EncodedString().write(toFile: CommandLine.arguments[1], atomically: true, encoding: .utf8)
print(key.publicKey.rawRepresentation.base64EncodedString())
SWIFT
xcrun swiftc "$WORK/key.swift" -o "$WORK/key" >> "$LOG" 2>&1 || stop "FAILED. Tell Claude: test key failed."
TESTKEY="$("$WORK/key" "$WORK/secret.txt")"
[ -n "$TESTKEY" ] || stop "FAILED. Tell Claude: test key is empty."

# The new one: exactly what people would get, but signed with the test key, like the old one.
# (A new version must always carry the same key as the old one, or Sparkle refuses it.)
NEW="$WORK/new/BareCut.app"
bundle "$NEW" "$WORK/program" && set_updates "$NEW" "$HOST" "$TESTKEY" && sign "$NEW" || stop "FAILED. Tell Claude: new copy failed."
ditto -c -k --sequesterRsrc --keepParent "$NEW" "$WORK/web/updates/BareCut-$V.zip" >> "$LOG" 2>&1 || stop "FAILED while packing. Tell Claude."
SIGNATURE="$("$SPARKLE/bin/sign_update" --ed-key-file "$WORK/secret.txt" "$WORK/web/updates/BareCut-$V.zip" 2>> "$LOG")"
echo "$SIGNATURE" | grep -q 'sparkle:edSignature=.*length=' || { echo "$SIGNATURE" >> "$LOG"; stop "FAILED. Tell Claude: test signing failed."; }
make_feed "$WORK/web/updates" "$HOST" "BareCut-$V.zip" "$V" "$B" "$SIGNATURE"

# The pretend old one: the same app with a lower number, looking for updates on this Mac.
OLD="$WORK/old/BareCut.app"; P="$OLD/Contents/Info.plist"
bundle "$OLD" "$WORK/program" && set_updates "$OLD" "$HOST" "$TESTKEY" \
  && plist "Set :CFBundleShortVersionString 0.9.1 (old, for the test)" "$P" && plist "Set :CFBundleVersion 1" "$P" \
  && plist "Add :NSAppTransportSecurity dict" "$P" && plist "Add :NSAppTransportSecurity:NSAllowsLocalNetworking bool true" "$P" \
  && sign "$OLD" || stop "FAILED. Tell Claude: old copy failed."

(cd "$WORK/web" && exec /usr/bin/python3 -m http.server "$PORT" --bind 127.0.0.1) >> "$LOG" 2>&1 &
SERVER=$!
sleep 1
curl -fsS -m 10 -o /dev/null "$HOST/updates/appcast.xml" 2>> "$LOG" || stop "FAILED. Tell Claude: test website did not start."
install_app "$OLD"
defaults delete app.barecut.mac SULastCheckTime 2>/dev/null
defaults write app.barecut.mac startQuietly -bool true
open "$PLACE"; sleep 2; copy_log

say ""
say "READY. The old copy is open in the top bar. Now take your hands off the mouse and keyboard for about two minutes."
say "BareCut should download the new version, close, and come back by itself. Nothing asks you anything."
say "Keep this window open until it says UPDATE WORKED. Then make one short recording."
say "(If nothing happens after three minutes: click the red dot, then More, then Check for updates.)"
for _ in $(seq 1 450); do
  if [ "$(build_number "$PLACE/Contents/Info.plist")" = "$B" ]; then
    sleep 4
    codesign --verify --deep --strict "$PLACE" >> "$LOG" 2>&1 && SEAL="its signature is fine" || SEAL="but its SIGNATURE IS BROKEN, tell Claude"
    pgrep -x BareCut >/dev/null && RUNS="it opened again" || RUNS="but it DID NOT OPEN AGAIN, tell Claude"
    say ""; say "UPDATE WORKED. This Mac now has BareCut $(version "$PLACE/Contents/Info.plist"), $SEAL, and $RUNS."
    say "Last step: double-click Build BareCut, so your normal copy is back."
    exit 0
  fi
  sleep 2
done
stop "Nothing was updated in 15 minutes, so the test stopped. Double-click Build BareCut to put the normal app back. Tell Claude: update test ran out of time."
