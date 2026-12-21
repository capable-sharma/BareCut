# BareCut: product requirements (PRD)

Dec 19, 2026 · Saksham

BareCut is a small app that records the screen, the person, or both, and saves the video straight to the Desktop. It opens from the top bar, needs no account, and never gets in the way of the app being shown. Mac comes first, then Windows.

## Why build it

Recording a quick explanation should take one click. Today it often means signing up, uploading, or opening an editor that nobody asked for. The Mac’s built-in recorder is simple, but it makes it hard to tell whether recording is on, and it does not put the person and the screen together.

| Who | What they need |
| --- | --- |
| People explaining work to a team | Show a screen and talk over it, then drop the file in a chat |
| People showing a problem to an AI tool | A short local video, with the important part highlighted |
| Teachers, students and creators | Switch between their face and their screen without editing |

**Goals for version 1**

- A first-time user records and finds the video without help.
- It is always clear whether recording is on.
- The app being shown works exactly as it does without BareCut, including clicks and typing.
- No recording is ever lost.

**Not in version 1:** accounts, cloud storage, sharing links, captions, and any editing beyond a simple trim.

## How it works

The person sees one choice at a time. The [clickable mockups](mockups/BareCut%20mockups.html) show every screen.

**0. First open.** Opened straight from the download, BareCut offers to move itself to Applications. On a Mac that never ran it, one welcome window asks for the camera, the microphone and the screen, one after another, and BareCut reopens by itself after the screen is allowed.

**1. Start.** Click the red dot icon in the top bar, or the Dock icon. BareCut can open by itself when the Mac starts, so the dot is always there. A small menu drops down under the icon: what to record, the layout, the camera, the microphone, the Mac’s own sound, where to save, and Record. The last choices are already set.

![The question on the first open, and the message before quitting](images/home.png)

![The menu under the top bar icon, and picking one window to record](images/start.png)

**2. Choose a layout.** Round camera, square camera, side by side, screen only or camera only. Side by side shows two cards on a soft background. Drag to resize. In the first three, the screen and the camera can swap places.

![Choosing side by side, and the finished side by side video](images/layouts.png)

**3. Record and keep working.** Click, type and scroll in the app being shown, as usual. A thin strip at the top right shows a blinking red dot, the time, the sound level, stop and pause. The other tools fade until the pointer comes near. The camera moves to the other corner when the pointer needs that space, then returns.

![Typing a note in the app while it records, and the camera moved to the other corner](images/app-works.png)

**Sound.** With System sound on, a song or video playing on the Mac is recorded too. It gets quieter while the person talks and comes back about a second later. If BareCut can hardly hear the person in the first 10 seconds, a message shows which microphone is in use.

![System sound turned on in the menu, and the message when the microphone is too quiet](images/sound.png)

**4. Point with the neon pen.** Each line fades after about 3 seconds. Viewers see the line, but never the strip or the tools.

![Drawing with the neon pen, and the same moment in the final video without any buttons](images/pen.png)

**5. Switch.** The person’s own screen stays full and unchanged. Only the video changes: the camera goes big and the screen goes small, or back. A small “Your video” picture shows what viewers get.

![The person’s screen after a switch, and the final video at the same moment](images/switch.png)

**6. Stop.** The video is already saved to the Desktop, or the folder the person picked. A small preview appears in the corner, like a Mac screenshot, then goes away by itself. Drag it into any app, or click it to trim, delete or share.

![Trimming the video in its window, and dragging the preview into a chat](images/after.png)

## Requirements

| # | Feature | How it must behave |
| --- | --- | --- |
| 1 | Menu | Drops down under the top bar icon, or opens from the Dock. Remembers the last choices |
| 2 | Record area | Full screen, one whole window, or a dragged area. With two or more screens, the one under the pointer stays bright and has a Record this screen button. The outline never blocks clicks |
| 3 | Layouts | Round, square, side by side, screen only and camera only. The first three can be resized, and the screen and camera can swap. Screen only never turns the camera on |
| 4 | The app being shown | Every click, key and scroll works while recording. BareCut never takes the typing cursor |
| 5 | Recording strip | Dot, time, sound level, stop and pause are always visible. It warns when the microphone hears little or nothing. It can be dragged to either side, and is never in the video |
| 6 | Camera | Moves and resizes during a recording. Clicks pass through it, and it moves out of the pointer’s way. The Mac’s own camera effects and Presenter Overlay work too |
| 7 | Neon pen | Control + Cmd + G (Windows: Ctrl + Alt + G). While it is on, clicks and drags draw, and typing and scrolling still reach the app. Press again for the normal pointer |
| 8 | Live switch | Control + Cmd + E (Windows: Ctrl + Alt + E). Only the video changes, with no cut. The person’s screen stays the same |
| 9 | Shortcuts | Active only during a recording. Every other key goes to the app in use |
| 10 | Full-screen apps | Strip and camera float on top, and the app stays in full screen |
| 11 | Saving | Written to disk while recording, as a normal MP4. Desktop by default, or Movies, Downloads or any folder |
| 12 | Preview | Shows in the corner for about 10 seconds, with no countdown. Drag to share or click to open |
| 13 | Video window | Play, trim, Done, delete and share. Delete moves the file to the Trash, so it can be brought back |
| 14 | Speed | Other apps must not feel slower during a recording |
| 15 | Privacy | No account and no tracking. Sends nothing to the internet, and only downloads its own updates. Asks only for screen, camera and microphone |
| 16 | System sound | Off until turned on. Joined with the voice in one track, and quieter while the person talks. In Window mode, only that app’s sound |
| 17 | Always there | A normal app in Applications and the Dock. Asks once, after the first saved video, whether to open when the Mac starts. Then only the icon appears, with the camera and microphone off |
| 18 | Never stuck | Stopping never waits forever. A video that could not be saved is kept, and finished the next time the app opens |
| 19 | Video size | Normal or Small. Normal uses about 24 MB a minute |

## Brand

| Part | Rule |
| --- | --- |
| Name | BareCut, one word |
| Logo | A solid red circle inside a clean white ring, on black. No bevels, shadows or extra shapes |
| Main colours | Signal red #FF3B30, charcoal #0B0D0E and #1E2022, white |
| Accent colours | Lilac #C9D1FF, yellow #FFD84D and pink #FFC7D6, in the film and on the website. Neon pink for the pen only |
| Words | Short and plain. “Just press record.” |

## Build plan

Build a native Mac app with Apple’s own screen recorder, because it can leave the app’s own buttons out of the video. Each step ends with a version that runs on a real Mac, and the next step starts only when that one passes.

**Status on 20 December 2026:** steps 1 to 4 work on one MacBook Air with macOS 26 (version 0.8). Version 0.9 adds the Dock, opening with the Mac, and a file for friends. It still has to be tested. Version 0.9.1 (20 December) lets the person choose between two screens, and stops and saves if the recorded screen is unplugged. Both worked in a test on two screens. It also waits when macOS asks about screen access, so that question stays out of the video. That part has not been seen working yet, because macOS rarely asks. Version 0.9.3 (21 December) adds a welcome window and moves itself to Applications. Version 0.9.2 (20 December) updates itself while nobody is using it, and there is now a website with a download page. The updater still has to be tested. The longest recording so far is 13 minutes 31 seconds, with none of its 24,305 pictures lost and the Mac’s heat level normal throughout.

1. **Record the screen.** Icon, menu, record area, microphone, strip and saving. Done when a saved video plays with sound, the strip is not in it, and the app being shown never loses a click or key.
2. **Add the camera and the switch.** Five layouts, resizing, and the live switch. Done when ten switches leave one clean video with sound in step.
3. **Add the pen.** Neon pen, both shortcuts, and the camera moving out of the way.
4. **Finish.** Preview, trim window, and drag and drop. Done when it matches the mockups.
5. **Make it safe to share.** Run every check below, then sign the app and have Apple check it, so it opens on any Mac without a warning.
6. **Windows.** Start once the Mac version is stable. The design stays, and the recording part is written again.

## Checks before release

- [ ] A full walkthrough of one app while recording it: menus, typing, scrolling and drag and drop all work on the first try
- [ ] 15 minutes of normal work while recording (browser, VS Code, Slack, video call), with no lost click, key or typing cursor
- [ ] A button behind the camera works on the first click
- [x] Full-screen app stays in full screen from start to stop
- [x] After a switch, the person’s screen looks the same and the video has the new layout
- [ ] One-hour recording, with sound and picture still in step
- [x] App forced to quit mid-recording, and the video so far still opens
- [ ] Disk almost full: a warning, then a clean stop and save
- [ ] Camera or microphone unplugged mid-recording
- [ ] Permission refused: a clear message and a link to the right setting
- [ ] Laptop lid closed mid-recording
- [x] Two screens: the chosen one is recorded, and unplugging it saves the video
- [ ] No visible slowdown in a video call or a heavy web page
- [ ] Strip and tools missing from the video on every supported macOS version
- [ ] Trim, delete and share work, and a deleted video can be brought back from the Trash
- [ ] App signed and checked by Apple before each release
- [x] System sound recorded with the voice, and quieter while the person talks
- [ ] Runs on a second Mac, on an Intel Mac, and on macOS 14 and 15
- [ ] After a restart, the red dot is in the top bar and the camera stays off

## Launch

Launch free, grow in three rounds, and decide on a price once people keep using it.

1. **10 friends and colleagues.** They get a test file and allow it once with Open Anyway, so this round does not need the Apple account. Start with one friend, and watch three of them record for the first time. Move on when all 10 can do it alone.
2. **100 people.** One-page website on Vercel with the launch film and a download button. Share on LinkedIn, in college groups and in Mac communities. Move on after a week with no lost recording.
3. **Everyone.** Product Hunt, short clips on LinkedIn, X and YouTube, and Homebrew for developers.

**Message:** “Just press record. No account, no cloud, no time limit. Your videos stay yours.” Start from the problem people already feel, then show the live switch. Post the launch film only once the download button works.

**What people use today** (US prices, checked December 2026)

| App | Free version | Paid price | Where BareCut differs |
| --- | --- | --- | --- |
| [Loom](https://toolfolio.com/articles/best-ai-screen-recorders-compared-free-and-paid-screen-recording-tools-with-ai-captions-auto-zoom-and-editing-for-mac-windows-and-chrome) | 25 videos, 5 minutes each | $18 per user a month | No limits and no account |
| [Screen Studio](https://toolfolio.com/articles/best-ai-screen-recorders-compared-free-and-paid-screen-recording-tools-with-ai-captions-auto-zoom-and-editing-for-mac-windows-and-chrome) | None | $9 a month, billed yearly | Free, with only a quick trim |
| [CleanShot X](https://toolfolio.com/articles/best-ai-screen-recorders-compared-free-and-paid-screen-recording-tools-with-ai-captions-auto-zoom-and-editing-for-mac-windows-and-chrome) | None | $35 once | Built around screen plus camera |
| [Cap](https://toolfolio.com/articles/best-ai-screen-recorders-compared-free-and-paid-screen-recording-tools-with-ai-captions-auto-zoom-and-editing-for-mac-windows-and-chrome) | Full recorder and editor, personal use | $58 once for work use | Simpler, with no editor to learn |

**Costs:** Apple’s developer program is [99 USD a year](https://developer.apple.com/support/enrollment/jp/). The website can start on a free Vercel address.

**Price later:** keep recording free, and test a one-time price for extras once people ask for them.

## How success is measured

The app has no tracking, so these come from the website, feedback and short calls. Targets are a starting proposal.

| Measure | Target |
| --- | --- |
| First recording done without help | 9 of 10 testers |
| Lost recordings reported | 0 |
| Testers still using it after two weeks | 5 of 10 |
| Downloads in the first month of public launch | 500 |

## Risks

| Risk | What to do |
| --- | --- |
| Cap is already free for personal use | Compare side by side before round 2. Win on simplicity and the live switch |
| A macOS update shows the strip in videos | Test on each new macOS version before it is released |
| Homebrew says no at first | It asks for [225 GitHub stars](https://docs.brew.sh/Package-Acceptance-Policy) when the owner submits, and normally a project at least 30 days old. Submit after Product Hunt |
| The shortcuts clash with another app | Use rare key combinations, only while recording. The buttons on the strip always work |
| A friend’s Mac blocks the test file | Send the steps with the file. Use personal Macs, because a work Mac may not allow it. Never ask strangers to do this |
| The Mac gets warm during long recordings | BareCut uses about 82% of one processor core with the Mac’s camera effects on, and about 14% is its own work. Measure again with the effects off |
| People mix up the name with BeeCut or Basecut, which are also video editors | Always show the red dot logo next to the name, and check trademarks before round 2 |

## Open decisions

| Decision | Suggestion | Needed by |
| --- | --- | --- |
| Is the name BareCut free to use? | Keep BareCut (decided). Still check app stores, trademarks and website addresses | Round 2 |
| Public code on GitHub | Yes, for trust and for Homebrew | Round 1 |
| Apple developer account | Join before anyone outside the 10 friends gets it | Round 2 |
