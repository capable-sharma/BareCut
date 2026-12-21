# Shared steps for the .command files. Not for double-clicking.
# Every file that uses this sets LOG first.
CACHE="$HOME/Library/Caches/BareCutBuild"
SPARKLE="$CACHE/Sparkle-2.9.4"
SPARKLE_SUM="19d8bd8b183dec2cd8996b3f6fe89219001bb63e19b7ccc334f5d4b9e90aa9fe"
KEY_NAME="barecut"
SITE=""; KEY=""
[ -f update-settings.txt ] && . ./update-settings.txt

say() { echo "$1" | tee -a "$LOG"; }
stop() { say ""; say "$1"; exit 1; }
plist() { /usr/libexec/PlistBuddy -c "$1" "$2"; }
version() { plist 'Print CFBundleShortVersionString' "${1:-Info.plist}" 2>/dev/null; }
build_number() { plist 'Print CFBundleVersion' "${1:-Info.plist}" 2>/dev/null; }

need_tools() {
  xcode-select -p >/dev/null 2>&1 && return
  say "Apple's free tools are missing. Click Install in the window that opens, wait for it to finish, then double-click this file again."
  xcode-select --install; exit 1
}

# The updater library. Unpacked once, after checking that the file is exactly the one we saved.
get_sparkle() {
  [ -f "$SPARKLE/.ready" ] && return
  [ "$(shasum -a 256 Vendor/Sparkle-2.9.4.zip | cut -d' ' -f1)" = "$SPARKLE_SUM" ] || stop "The updater file in Vendor is damaged. Tell Claude: Sparkle check failed."
  rm -rf "$SPARKLE"; mkdir -p "$SPARKLE"
  ditto -x -k Vendor/Sparkle-2.9.4.zip "$SPARKLE" >> "$LOG" 2>&1 || stop "Could not unpack the updater. Tell Claude: Sparkle unpack failed."
  xattr -cr "$SPARKLE"; touch "$SPARKLE/.ready"
}

# compile OUTPUT CHIP...
compile() {
  local out="$1" parts=() chip; shift
  for chip in "$@"; do
    say "Building for $chip..."
    xcrun swiftc -O -swift-version 5 -module-name BareCut -target "$chip-apple-macos14.0" \
      -F "$SPARKLE" -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks \
      Sources/*.swift -o "$out-$chip" >> "$LOG" 2>&1 || return 1
    parts+=("$out-$chip")
  done
  lipo -create "${parts[@]}" -output "$out" >> "$LOG" 2>&1
}

# bundle APP PROGRAM: puts the app together, without signing it
bundle() {
  local app="$1" f="$1/Contents/Frameworks/Sparkle.framework"
  rm -rf "$app"; mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$app/Contents/Frameworks"
  cp "$2" "$app/Contents/MacOS/BareCut" && cp Info.plist "$app/Contents/Info.plist" && cp AppIcon.icns "$app/Contents/Resources/AppIcon.icns" || return 1
  cp "$SPARKLE/LICENSE" "$app/Contents/Resources/Sparkle licence.txt"
  ditto "$SPARKLE/Sparkle.framework" "$f" || return 1
  # Only needed while building.
  rm -rf "$f/Headers" "$f/PrivateHeaders" "$f/Modules" "$f/Versions/B/Headers" "$f/Versions/B/PrivateHeaders" "$f/Versions/B/Modules"
}

# set_updates APP SITE KEY: where this copy looks for new versions, and the key they must be signed with
set_updates() {
  [ -n "$2" ] && [ -n "$3" ] || return 0
  plist "Add :SUFeedURL string $2/updates/appcast.xml" "$1/Contents/Info.plist" && plist "Add :SUPublicEDKey string $3" "$1/Contents/Info.plist"
}

# sign APP: from the inside out. No Apple account needed. The fixed name lets macOS remember the permissions after each new version.
sign() {
  local f="$1/Contents/Frameworks/Sparkle.framework"
  xattr -cr "$1"
  codesign --force --sign - "$f/Versions/B/Autoupdate" >> "$LOG" 2>&1 \
    && codesign --force --sign - "$f/Versions/B/Updater.app" >> "$LOG" 2>&1 \
    && codesign --force --sign - "$f" >> "$LOG" 2>&1 \
    && codesign --force --sign - --identifier app.barecut.mac -r='designated => identifier "app.barecut.mac"' "$1" >> "$LOG" 2>&1 \
    && codesign --verify --deep --strict --verbose=2 "$1" >> "$LOG" 2>&1
}

# install_app APP: closes BareCut and puts this copy in Applications. Sets PLACE.
install_app() {
  pkill -x BareCut; sleep 1
  PLACE="/Applications/BareCut.app"
  rm -rf "$PLACE" 2>/dev/null
  if ditto "$1" "$PLACE" >> "$LOG" 2>&1; then rm -rf "$HOME/Applications/BareCut.app"
  else
    PLACE="$HOME/Applications/BareCut.app"; mkdir -p "$HOME/Applications"; rm -rf "$PLACE"
    ditto "$1" "$PLACE" >> "$LOG" 2>&1 || stop "COPY FAILED. Tell Claude: copy failed."
  fi
}

# While BareCut is open, quietly copy its notes here, so Claude can read them if something goes wrong.
copy_log() {
  nohup bash -c 'while pgrep -x BareCut >/dev/null; do cp "$0" "$1" 2>/dev/null; sleep 4; done; cp "$0" "$1" 2>/dev/null' \
    "$HOME/Library/Logs/BareCut.log" "$PWD/app.log" >/dev/null 2>&1 &
  disown
}

# make_dmg APP OUTPUT: the file people download. Its window shows BareCut, an arrow and Applications.
# Finder lays out the window, so the first time macOS may ask whether Terminal may control Finder. Click OK.
# If that is refused, the file still works, only without the arrow.
make_dmg() {
  local box rw dev mnt name ok
  box="$(mktemp -d)"; rw="$(mktemp -u).dmg"
  ditto "$1" "$box/BareCut.app" && ln -s /Applications "$box/Applications" && mkdir "$box/.background" || { rm -rf "$box"; return 1; }
  tiffutil -cathidpicheck dmg/background.png dmg/background@2x.png -out "$box/.background/background.tiff" >> "$LOG" 2>&1 \
    || cp dmg/background.png "$box/.background/background.tiff"
  hdiutil create -volname "BareCut" -srcfolder "$box" -size 60m -fs HFS+ -format UDRW -ov "$rw" >> "$LOG" 2>&1 || { rm -rf "$box"; return 1; }
  rm -rf "$box"
  local info; info="$(hdiutil attach -readwrite -noverify -noautoopen "$rw" 2>> "$LOG")" || { rm -f "$rw"; return 1; }
  dev="$(echo "$info" | awk '/\/Volumes\//{print $1; exit}')"
  mnt="$(echo "$info" | sed -n 's#.*\(/Volumes/.*\)$#\1#p' | head -1)"
  name="$(basename "$mnt")"
  echo "dmg window on $dev at $mnt" >> "$LOG"
  osascript >> "$LOG" 2>&1 <<APPLESCRIPT || echo "Finder layout skipped, the file works without the arrow" >> "$LOG"
tell application "Finder"
  tell disk "$name"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set the bounds of container window to {200, 120, 860, 548}
    set o to the icon view options of container window
    set arrangement of o to not arranged
    set icon size of o to 112
    set text size of o to 13
    set background picture of o to file ".background:background.tiff"
    set position of item "BareCut.app" of container window to {170, 200}
    set position of item "Applications" of container window to {490, 200}
    update without registering applications
    delay 1
    close
  end tell
end tell
APPLESCRIPT
  sync; sleep 1
  hdiutil detach "$dev" >> "$LOG" 2>&1 || { sleep 3; hdiutil detach -force "$dev" >> "$LOG" 2>&1; }
  hdiutil convert "$rw" -format UDZO -imagekey zlib-level=9 -ov -o "$2" >> "$LOG" 2>&1
  ok=$?; rm -f "$rw"; return $ok
}

# make_feed FOLDER SITE ZIPNAME VERSION BUILD SIGNATURE: the small list that BareCut reads to find new versions
make_feed() {
  local notes
  notes="$(sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' "What is new.txt" | sed -n 's/^- \(.*\)$/<li>\1<\/li>/p')"
  cat > "$1/appcast.xml" <<XML
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
<channel><title>BareCut</title><language>en</language>
<item>
<title>BareCut $4</title>
<pubDate>$(LC_ALL=C date '+%a, %d %b %Y %H:%M:%S %z')</pubDate>
<sparkle:version>$5</sparkle:version>
<sparkle:shortVersionString>$4</sparkle:shortVersionString>
<sparkle:minimumSystemVersion>14.0</sparkle:minimumSystemVersion>
<description><![CDATA[<ul>$notes</ul>]]></description>
<enclosure url="$2/updates/$3" type="application/octet-stream" $6/>
</item>
</channel></rss>
XML
}
