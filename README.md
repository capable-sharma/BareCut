<img src="docs/images/logo.png" alt="BareCut logo" width="96">

# BareCut

**Just press record.** BareCut is a small Mac app that records your screen, your camera, or both, and saves the video straight to your Desktop. No account, no cloud, no time limit.

![The BareCut menu, and picking one window to record](docs/images/start.png)

**Status:** test version 0.9.2, for macOS 14 or newer. It has run on one Mac so far (Apple chip, macOS 26).

## What it does

- Records the full screen, one window, or an area
- With two screens, shows which one will be recorded and lets you choose
- Five layouts: round camera, square camera, side by side, screen only, camera only
- Switches the screen and the camera while recording (Control + Command + E)
- Neon pen that fades by itself (Control + Command + G)
- Records the Mac's own sound too, and lowers it while you talk
- Its own buttons never show in the video
- Trim, delete, share, or drag the video into any app

## Build it on your Mac

1. Get the code: `git clone https://github.com/capable-sharma/BareCut.git`
2. Double-click **Build BareCut.command**. If Apple's free developer tools are missing, it opens their installer. Run it again after that.
3. BareCut opens by itself, and is saved in your Applications folder.
4. Allow Screen Recording, Camera and Microphone when the Mac asks.

If the Mac blocks the build file, open Terminal, type `bash ` with a space after it, drag the file into the window, and press Return.

## Make a file for friends

Double-click **Make BareCut for friends.command**. It makes `BareCut.dmg` for Apple and Intel Macs. The app is not checked by Apple yet, so each person has to allow it once. Send them the steps in [How to open BareCut.txt](How%20to%20open%20BareCut.txt) with the file. The first time, your Mac may ask whether Terminal may control Finder: click OK, so the download window gets its arrow.

## Put a new version online

Double-click **Make website files.command**, then push to GitHub. The steps, and the first-time setup, are in [docs/Put BareCut online.md](docs/Put%20BareCut%20online.md).

To see an update happen without any website, double-click **Test an update.command**.

## Where things are

| Folder or file | What it is |
| --- | --- |
| `Sources/` | The app's code, in Swift |
| `website/` | The landing page, the install page and the how-to clips |
| `tools.sh`, `Vendor/` | Shared build steps, and Sparkle, the open-source updater |
| `CONTEXT.md` | Everything needed to continue the work: decisions, how it works, problems already solved, next steps |
| `docs/PRD.md` and `docs/BareCut PRD.pdf` | Product requirements |
| `docs/mockups/BareCut mockups.html` | Clickable mockups. Download the file and open it in a browser |
| `docs/launch-video/` | Launch film, and what is needed to change it |

## Privacy

BareCut sends nothing to the internet. It only downloads new versions of itself. It keeps a small log on your own Mac, in `~/Library/Logs/BareCut.log`. The log has times, errors, device names, video names and the names of apps picked in Window mode. It never has video, sound or typed text.
