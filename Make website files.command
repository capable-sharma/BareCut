#!/bin/bash
# Double-click me for every new version. I make the download and the update, and put both in the website folder.
# Nothing goes online until you push to GitHub.
cd "$(dirname "$0")" || exit 1
LOG="$PWD/website.log"; : > "$LOG"
. ./tools.sh
say "BareCut website files, $(date '+%d %b %H:%M:%S')"
need_tools; mkdir -p "$CACHE"; get_sparkle

save_settings() {
  cat > update-settings.txt <<TXT
# Where BareCut looks for new versions, and the public half of the key that proves they are yours.
# "Make website files.command" fills this in the first time. Both lines are safe to share. The secret half stays in your Mac's Keychain.
SITE="$SITE"
KEY="$KEY"
TXT
}

if [ -z "$SITE" ]; then
  echo; echo "What is the address of your website? For example https://barecut.vercel.app"
  echo "Every copy of BareCut will look there for updates, so it has to stay the same."
  read -r -p "Address: " SITE
  SITE="$(echo "$SITE" | tr -d ' "' | sed 's#/*$##')"
  echo "$SITE" | grep -Eq '^https://[A-Za-z0-9.-]+\.[A-Za-z]{2,}$' || stop "That does not look like a website address. It starts with https:// and has nothing after the name. Double-click this file again."
fi
curl -fsS -m 20 -o /dev/null "$SITE" 2>> "$LOG" || stop "$SITE does not open. Put the website online first, then double-click this file again."

MINE="$("$SPARKLE/bin/generate_keys" --account "$KEY_NAME" -p 2>/dev/null)"
if [ -z "$KEY" ]; then
  if [ -z "$MINE" ]; then
    say "Making your secret key. It stays in this Mac's Keychain."
    "$SPARKLE/bin/generate_keys" --account "$KEY_NAME" >/dev/null 2>> "$LOG" || stop "Could not make the key. Tell Claude: key failed."
    MINE="$("$SPARKLE/bin/generate_keys" --account "$KEY_NAME" -p 2>/dev/null)"
  fi
  KEY="$MINE"
fi
[ -n "$MINE" ] && [ "$MINE" = "$KEY" ] || stop "This Mac does not have the secret key that BareCut's updates are signed with. Nothing was changed. Use the Mac where you first ran this, or copy the key from your backup (see docs/Put BareCut online.md)."
save_settings

V="$(version)"; B="$(build_number)"
OLD="$(sed -n 's#.*<sparkle:version>\([0-9]*\)</sparkle:version>.*#\1#p' website/updates/appcast.xml 2>/dev/null | head -1)"
if [ -n "$OLD" ] && [ "$B" -le "$OLD" ]; then
  stop "The website already has build $OLD, and this is build $B. Raise both numbers in Info.plist first, or people will not get the update."
fi

WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
APP="$WORK/BareCut.app"; ZIP="BareCut-$V.zip"
say "Making BareCut $V (build $B). This takes about two minutes."
compile "$WORK/program" arm64 x86_64 || stop "FAILED. Tell Claude: website build failed."
bundle "$APP" "$WORK/program" || stop "FAILED while packing. Tell Claude."
set_updates "$APP" "$SITE" "$KEY" || stop "FAILED. Tell Claude: update settings failed."
sign "$APP" || stop "SIGNING FAILED. Tell Claude."
make_dmg "$APP" "$WORK/BareCut.dmg" || stop "FAILED while packing. Tell Claude."
ditto -c -k --sequesterRsrc --keepParent "$APP" "$WORK/$ZIP" >> "$LOG" 2>&1 || stop "FAILED while packing. Tell Claude."
say "If your Mac asks to use the key, click Always Allow."
SIGNATURE="$("$SPARKLE/bin/sign_update" --account "$KEY_NAME" "$WORK/$ZIP" 2>> "$LOG")"
echo "$SIGNATURE" | grep -q 'sparkle:edSignature=.*length=' || stop "Could not sign the update. Nothing was changed. Tell Claude: update signing failed."

# Everything worked, so now the website folder changes.
mkdir -p website/download website/updates
rm -f website/updates/BareCut-*.zip
cp "$WORK/BareCut.dmg" website/download/BareCut.dmg && cp "$WORK/$ZIP" "website/updates/$ZIP" || stop "Could not copy the files. Tell Claude."
make_feed website/updates "$SITE" "$ZIP" "$V" "$B" "$SIGNATURE"
echo "{\"version\": \"$V\", \"bytes\": $(stat -f%z website/download/BareCut.dmg)}" > website/download/version.json
say "DONE. BareCut $V is in the website folder."
say "Now push to GitHub. The website updates by itself, and BareCut puts the new version in by itself, within about a day."
exit 0
