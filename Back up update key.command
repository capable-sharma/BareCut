#!/bin/bash
# Double-click me once. I save a copy of the secret key that signs BareCut's updates.
cd "$(dirname "$0")" || exit 1
LOG=/dev/null
. ./tools.sh
mkdir -p "$CACHE"; get_sparkle
OUT="$HOME/Desktop/BareCut secret update key.txt"
[ -e "$OUT" ] && stop "There is already a copy on your Desktop. Move it to a safe place first."
"$SPARKLE/bin/generate_keys" --account "$KEY_NAME" -x "$OUT" || stop "There is no key on this Mac yet. Run Make website files first."
chmod 600 "$OUT"
echo; echo "Saved on your Desktop: BareCut secret update key.txt"
echo "Put what is inside into your password manager, then delete the file and empty the Trash."
echo "Anyone who has it could send a false update to your users, so never put it on GitHub or in a chat."
open -R "$OUT"
