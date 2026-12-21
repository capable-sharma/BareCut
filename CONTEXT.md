# BareCut: context for continuing the work

Last updated 21 December 2026, at version 0.9.3 (build 13). Update this file whenever a decision, a version or a next step changes.

## 1. What BareCut is

A small, local-only screen and camera recorder for Mac. Windows comes later. It is for people who find Loom too much: press record, talk, stop, and the video is on the Desktop. It is free, with no account and no cloud. A one-time price for extras may come later.

- Product requirements: `docs/PRD.md`
- Screens: `docs/mockups/BareCut mockups.html`
- Launch film: `docs/launch-video/BareCut launch film.mp4`

## 2. Product rules (already decided)

- **Keep it simple.** One choice at a time, and never many options. New settings need a very good reason.
- **The app being recorded must keep working normally.** BareCut never takes a click, a key or the typing cursor.
- **BareCut's own buttons never appear in the video.** Only the pen's lines do.
- **The name is BareCut**, one word. Video files are still called `Bare Cut 19 Dec 7.33 PM.mp4`.
- **Logo:** a solid red circle inside a clean white ring, on black. Main red is #FF3B30.
- **Screen only never turns the camera on.**
- **Window means the whole window** the person sees, not a piece of it.
- **Two or more screens:** in Full screen, the screen under the pointer is bright with a **Record this screen** button, and the others are dimmed. The Record button in the menu records the screen the menu is on. With one screen, nothing of this appears.
- **Video size:** only Normal and Small.
- **Shortcuts are fixed,** with no setting: pen Control + Command + G, switch Control + Command + E, Esc turns the pen off. They work only while recording.
- **Side by side** shows two cards on a soft background.
- **System sound** is off until the person turns it on, and gets quieter while they talk.
- **Always there:** a normal app in Applications and the Dock, which can open when the Mac starts. No Terminal for users.
- **Saving:** Desktop by default. Delete moves the video to the Trash.
- **Updates:** BareCut looks once a day and updates by itself, without asking. It waits until none of its windows are open and nobody has touched the Mac for 30 seconds (`isQuiet`), and never does it during a recording. Afterwards it comes back without opening its menu.
- **First open (0.9.3):** a Mac that never ran BareCut (`Welcome.isNeeded`: neither `welcomed` nor `askedAboutLogin` is set) gets one welcome window that asks for camera, microphone and screen, one at a time, with ticks. For the screen, a second copy of BareCut started with `--screen-check` notices the yes, and BareCut reopens by itself. "Keep BareCut in the top bar?" is asked after the first saved video. **People who used BareCut before must never see any of this**: they already have `askedAboutLogin`, so their start is unchanged.
- **Opened from the download:** BareCut offers "Move to Applications", copies itself there (an older copy goes to the Trash), removes the download mark, and opens the copy (`Mover`).
- **Download window:** BareCut, a red arrow and Applications on a light background (`dmg/`), and nothing else.
- **Privacy promise:** BareCut sends nothing to the internet. It only downloads new versions of itself.
- **Website:** flat colours from the launch film (lilac #C9D1FF, yellow #FFD84D, pink #FFC7D6, red #FF3B30 for the record dot and Download, black words, white), left-aligned, one typeface (Archivo). No gradients, badges or rounded-card rows. The first screen is a working demo, with the menu behind the red dot. Pictures first, few words. Download starts the file and changes nothing on the page. Help for a Mac that does not open BareCut belongs in Questions, in a calm tone, not on the install page. People never need to see GitHub.
- **Words in the app** are short and plain.

## 3. How to build and release

| Step | How |
| --- | --- |
| Build and install on this Mac | Double-click `Build BareCut.command`. It writes `build.log`, installs to `/Applications`, opens the app, and copies the app's log to `app.log` while BareCut is open |
| Make the file for friends | Double-click `Make BareCut for friends.command`. It makes `BareCut.dmg` for Apple and Intel Macs, and writes `friends.log` |
| Put a version online | Double-click `Make website files.command`, then push. It makes the download, the signed update and the update list inside `website/`. First-time setup: `docs/Put BareCut online.md` |
| Test the updater | Double-click `Test an update.command`. It needs no website |
| New version | Change `What is new.txt`. Raise `CFBundleShortVersionString` and `CFBundleVersion` in `Info.plist` |

There is no Xcode project. The shared steps are in `tools.sh`. The scripts call `swiftc` directly on `Sources/*.swift`, with macOS 14 as the oldest supported version and Swift 5 mode.

The app is signed without an Apple account (ad-hoc), with a fixed identity rule: `identifier "app.barecut.mac"`. Because of that rule, macOS keeps the permissions after each rebuild. Keep the identifier the same. Switching to an Apple Developer ID will probably ask for the permissions once more.

**The update key.** Every update is signed with a secret key. It lives only in the Keychain of the Mac where `Make website files.command` first ran, under the name `barecut`. The public half and the website address are in `update-settings.txt`, and every copy of BareCut carries them. If the secret key is lost, nobody can get updates anymore and everyone has to download the app again. `Back up update key.command` saves a copy. Never commit it and never paste it in a chat. A copy built with empty settings has its updater switched off.

## 4. How the code works

Plain Swift and AppKit. One outside library: Sparkle 2.9.4 for updates, in `Vendor` without its sandbox parts.

| File | What it does |
| --- | --- |
| `main.swift` | Starts the app |
| `AppController.swift` | Ties everything together: icon, menu, start, stop, pen, switch, pause, preview, login, quitting. Four states: idle, starting, recording, saving |
| `Recorder.swift` | Takes pictures and sound from macOS, lifts the voice, writes the file. `Saver`, in the same file, makes the MP4 and rescues unfinished videos |
| `Mixer.swift` | Joins the microphone and the Mac's sound into one stereo track |
| `Painter.swift` | Camera feed, face position, and joining screen and camera into one picture on the graphics chip |
| `Stage.swift` | The live camera on screen, the "Your video" preview, moving and resizing, and the pen |
| `Panels.swift` | Menu, recording strip, area and window pickers, messages, the preview in the corner |
| `Player.swift` | The video window: play, trim, done, delete, share |
| `HotKeys.swift` | The shortcuts |
| `Updates.swift` | Finds, downloads and installs new versions through Sparkle, in a quiet moment |
| `Welcome.swift` | The first-open window, and moving BareCut to Applications |
| `Support.swift` | Log, settings, folders, windows, microphones, cameras, opening at login, heat notes |

**How a recording runs**

1. ScreenCaptureKit sends the screen at 30 pictures a second, with our own app left out. Only the pen's window is let back in.
   Nothing is written during the first 0.8 seconds (`Recorder.held`). If macOS asks its question about screen access in that time, the video starts after the answer (`macIsFine`).
2. AVFoundation sends the camera and the microphone. The microphone's times are moved onto the Mac's main clock.
3. 30 times a second, `Painter` makes one finished picture, and AVAssetWriter adds it to a `.mov` in `~/Library/Application Support/BareCut/Working`. That file stays usable after a crash, because a piece is closed every 2 seconds.
4. On stop, the file becomes an MP4 without losing quality, and the working file is removed.
5. When BareCut opens, it finishes any working file that was left behind.

**Sound**

- The voice is lifted to a steady level, and the room stays quiet when nobody talks.
- With System sound on, both sounds go into one track, because most players play only the first track.
- The Mac's sound is at 90%, and 20% while the person talks. It comes back about a second after the last word.
- In Window mode, only that app's sound is recorded.

## 5. Problems already solved (do not bring them back)

| Problem | Cause and fix |
| --- | --- |
| The app froze after pressing stop | The screen stream broke at the same moment (error -3805) and macOS never answered. Now nothing changes the stream once a stop begins, and every wait has a time limit (`waitAtMost`) |
| "Stop Sharing" in the Mac's menu showed a warning | Error -3817 means the person stopped it. It is treated as a normal stop |
| Update test said "improperly signed" (Sparkle error 3002) | The new copy in the test had no update key while the old one had. Every new version must carry the same `SUPublicEDKey` as the old one |
| Clicking the red dot over a full-screen app jumped to the desktop (0.9 to 0.9.2) | macOS keeps a Dock app's windows off another app's full-screen space. Over a full-screen app, BareCut leaves the Dock (`.accessory`) until the menu, recording, preview and video window are gone (`overFullScreen`, `backToDock`) |
| Window mode picked only a part of full-screen Chrome | Chrome is made of several windows. `Windows.whole` joins them |
| Camera settings closed our menu | Clicks on the top bar and Control Center no longer close it |
| Presenter Overlay showed a grey picture | While it is on, our own camera steps back |
| Option + Command + G also opened another app's search | The shortcuts now use Control + Command |
| Resizing the small screen went backwards | Dragging ignored which side it was on |
| A clear sheet over the whole screen cost power | The pen's window is full size only while the pen is on |
| The voice was missing without any warning | The check noticed only complete silence. Now a message appears after 10 seconds without a clear voice |
| A macOS question ("requesting to bypass the system private window picker") was in the video | macOS asks this from time to time, just after the capture starts. It cannot be switched off for an app like ours. Now the video waits for the answer. There is no official way to see the question, so `Windows.isMacQuestion` looks for a new small system window in the middle of a screen |
| Nobody could tell which screen would be recorded | It was the screen where the menu opened. Now the person sees it and can choose |
| BareCut disappeared after quitting | It can open at login, and the first quit explains how to bring it back |

## 6. What is tested

Tested on one MacBook Air with an Apple chip, on macOS 26, with versions 0.6 to 0.9.1:

- Longest recording 13 min 31 s: 0 of 24,305 pictures lost, sound and picture the same length, Mac's heat level normal
- Full screen, Window, Area, full-screen apps
- Round, square, side by side, switching and resizing
- Pen, including stopping while it is on
- System sound and lowering it during speech
- Trim, delete, Presenter Overlay, and getting a video back after a freeze
- `BareCut.dmg` builds for both chip types, and its signature is valid

**New in 0.9.1:** choosing between two screens works, and unplugging the recorded screen stops and saves the video (error -3815 in the log). **Not seen yet:** waiting for the macOS question. Window and Area recording have not been repeated in 0.9.1. The question comes rarely, so look in the log for "macOS asks about the screen" after it appears.

**0.9.3 tested on 21 December:** Move to Applications worked from the download (moved and reopened in 5 s), the download window got its arrow, and "Keep BareCut in the top bar?" came after the first saved video. The welcome window opened but was closed through Start after 4 s in that test, so its Allow steps and the reopen after the screen permission were not seen yet. Known: Start reacts to Return; the test reset should also delete `askedForScreen`. Saksham chose to keep it as it is for now.

**Tested on 21 December:** the updater. In `Test an update.command` the old copy found 0.9.2, downloaded it, waited for a quiet moment, installed it and came back without its menu, all by itself in about 15 seconds. The menu also opens over full-screen Chrome again. The website was checked in a browser on desktop and phone sizes.

**Known limit:** a window that is dragged to another screen during a Window recording is not followed there.

**Not tested yet:** any other Mac, Intel Macs, macOS 14 and 15, a restart with opening at login, a one-hour recording, unplugging a camera or microphone, a full disk, and lips matching the voice at the end of a long recording. The full list is in `docs/PRD.md`.

**Numbers to know**

- Normal size uses about 24 MB a minute, or 1.4 GB an hour.
- BareCut uses about 82% of one processor core with the Mac's Portrait and Studio Light effects on. About 14% is our own code, and the rest is macOS working inside the app. It has not been measured with the effects off.

## 7. Next steps

1. Put the website online (`docs/Put BareCut online.md`) and make the repository private.
2. **One friend tests `BareCut.dmg`.** They have to say what went wrong, because the app sends nothing. Ask for one line, a screenshot, and `~/Library/Logs/BareCut.log`.
3. **Add a "Report a problem" button** before going from 1 friend to 10. It should prepare the log, and the person chooses whether to send it.
4. **Join Apple's developer program** (99 USD a year) before sharing outside friends. Then sign with Developer ID and have Apple check each release, so it opens without a warning.
5. **Share it:** LinkedIn, college groups and Mac communities first. Product Hunt and Homebrew later.
6. **Build the Windows version** once the Mac version is stable. The design stays, and the recording part is written again.

**Still open**

- Should people be able to change to side by side in the middle of a recording? Today it can only be chosen before.
- Is the name free to use? BeeCut and Basecut are similar video apps. Check trademarks and website addresses before the public launch.
- Which licence should the code have? There is none yet. Decide before making the repository public.

## 8. Working on another Mac

1. Clone the repository and run `Build BareCut.command`.
2. Allow Screen Recording, Camera and Microphone once on that Mac.
3. Pull before you start and push when you finish, so both Macs have the same code.
4. If you work with Claude, ask it to read `CONTEXT.md` first. `CLAUDE.md` points there.

To find a problem, read `build.log` after a failed build, and `app.log` after a strange recording. Both stay on your Mac and are not uploaded.
