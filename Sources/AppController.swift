import AppKit
import AVFoundation
import ScreenCaptureKit
import Carbon.HIToolbox

/// Ties the icon, the menu, the recorder and the preview together.
@MainActor
final class AppController: NSObject, NSApplicationDelegate {
    private enum Phase { case idle, starting, recording, saving }
    private var phase = Phase.idle

    private var statusItem: NSStatusItem!
    private let menuPanel = FloatPanel(size: NSSize(width: 300, height: 266), level: .popUpMenu)
    private let menuView = MenuView(frame: .zero)
    private var pickPanels: [FloatPanel] = []
    private var outline: FloatPanel?
    private let stripPanel = FloatPanel(size: NSSize(width: 54, height: 320), level: .statusBar)
    private let strip = StripView()
    private let stage = Stage()
    private let penPanel = FloatPanel(size: NSSize(width: 100, height: 100), level: NSWindow.Level(rawValue: 23), shadow: false)
    private let pen = PenView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))
    private var penOn = false
    private var penSheet = NSRect.zero
    private var cpuBefore = 0.0
    private var scrollPause = 0.0
    private var scrollWatch: Any?
    private var paused = false
    private var pausedSince = Date()
    private var pausedSeconds = 0.0
    private var micInUse = false
    private var quietTicks = 0
    /// How often a clear voice was heard in this recording, in eighths of a second.
    private var voiceTicks = 0
    private var micName = ""
    private var note: FloatPanel?
    private var mainBefore: UInt64 = 0
    private var player: PlayerWindow?
    private var micCheck: AVCaptureSession?
    private var thumbPanel: FloatPanel?
    private var thumbLeft = 0.0

    private var recorder: Recorder?
    private var startedAt = Date()
    private var ticks = 0
    private var timer: Timer?
    private var activity: NSObjectProtocol?
    private var outsideClicks: Any?
    private var lastApp: NSRunningApplication?
    private var menuScreen: NSScreen = NSScreen.main ?? NSScreen.screens[0]
    private var areaScreenID: CGDirectDisplayID = 0
    private var pickedWindow: Windows.Info?
    private var quitAfterSave = false
    /// With two or more screens: the one under the pointer while the menu is open.
    private var chosenScreenID: CGDirectDisplayID = 0
    private var recordedScreenID: CGDirectDisplayID = 0
    private var screensAtMenu: [NSRect] = []
    /// True while the video waits for an answer to a question from macOS.
    private var waitingForMac = false
    private var updates: Updates?

    // MARK: Launch

    func applicationDidFinishLaunching(_ notification: Notification) {
        Log.trim()
        Log.write("---- BareCut started, macOS \(ProcessInfo.processInfo.operatingSystemVersionString), screen allowed = \(CGPreflightScreenCaptureAccess())")
        makeAppMenu()
        if AtLogin.runsFromDownload {
            Log.write("runs from the download: \(Bundle.main.bundlePath)")
            Mover.run()
            return
        }
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = Look.barIcon(dotVisible: true)
        statusItem.button?.toolTip = "BareCut"
        statusItem.button?.target = self
        statusItem.button?.action = #selector(iconClicked)

        menuPanel.contentView = menuView
        stripPanel.contentView = strip
        strip.onStop = { [weak self] in self?.stopRecording() }
        strip.onPause = { [weak self] in self?.togglePause() }
        strip.onPen = { [weak self] in self?.togglePen() }
        strip.onSwitch = { [weak self] in self?.switchPictures() }
        strip.onAdjust = { [weak self] in self?.toggleAdjust() }
        penPanel.contentView = pen
        penPanel.acceptsMouseMovedEvents = true
        penPanel.ignoresMouseEvents = true
        pen.onScroll = { [weak self] in self?.letScrollThrough() }
        menuView.onLayout = { [weak self] in self?.choose($0) }
        menuView.onEffects = { AVCaptureDevice.showSystemUserInterface(.videoEffects) }
        menuView.onMicMode = { [weak self] in self?.openMicMode() }
        menuView.onCamera = { [weak self] in self?.refreshMenu() }
        menuView.onMode = { [weak self] in self?.choose($0) }
        menuView.onRecord = { [weak self] in
            guard let self else { return }
            self.chosenScreenID = self.menuScreen.displayID
            self.recordPressed()
        }
        menuView.onShowLast = { [weak self] in self?.showLast() }
        menuView.onOpenSettings = { [weak self] in self?.openSettings("Privacy_ScreenCapture") }
        menuView.onChooseFolder = { [weak self] in self?.chooseFolder() }
        menuView.onQuit = { [weak self] in self?.quitPressed() }
        updates = Updates(isBusy: { [weak self] in self.map { $0.phase != .idle } ?? false })
        if updates != nil { menuView.onUpdates = { [weak self] in self?.closeMenu(); self?.updates?.check() } }

        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(appChanged(_:)), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        lastApp = NSWorkspace.shared.menuBarOwningApplication
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        let t = Timer(timeInterval: 0.125, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        t.tolerance = 0.02
        RunLoop.main.add(t, forMode: .common)
        timer = t

        let launch = Date()
        Task { [weak self] in
            // If BareCut was just reopened, let the old copy close first.
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            let saved = await Saver.rescue(to: Settings.folder, before: launch)
            if let u = saved.first { Settings.lastVideo = u; await self?.showThumb(u) }
        }
        // Give the top bar a moment to place the icon before opening the menu under it.
        // When the Mac opens BareCut by itself, only the icon appears. No menu and no camera.
        if AtLogin.openedByMac { Log.write("opened by the Mac at login"); return }
        // The same after an update that went in by itself.
        if Settings.startQuietly { Settings.startQuietly = false; Log.write("opened after an update, now version \(Updates.version)"); return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            guard let self else { return }
            // A Mac that never ran BareCut gets the welcome window. Everyone else gets the menu, as before.
            if Welcome.isNeeded { self.showWelcome() } else { self.openMenu() }
        }
    }

    private var welcome: Welcome?
    private func showWelcome() {
        let w = Welcome(onDone: { [weak self] in
            self?.welcome = nil
            self?.openMenu()
        }, onReopen: { [weak self] in self?.reopen() })
        welcome = w
        w.show()
    }

    /// Asked once: for new people after their first saved video, so the first minute has one question less.
    private func askAboutLogin() {
        guard !Settings.askedAboutLogin else { return }
        Settings.askedAboutLogin = true
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = "Keep BareCut in the top bar?"
        a.informativeText = "It opens by itself when your Mac starts, so the red dot is always there. The camera and microphone stay off until you open the menu. You can change this under More."
        a.addButton(withTitle: "Keep it there")
        a.addButton(withTitle: "Not now")
        AtLogin.set(a.runModal() == .alertFirstButtonReturn)
    }

    private func quitPressed() {
        closeMenu()
        if !Settings.knowsQuit {
            NSApp.activate(ignoringOtherApps: true)
            let a = NSAlert()
            a.messageText = "Quit BareCut?"
            a.informativeText = "The red dot leaves the top bar. To bring it back, open BareCut from Applications, or press Command and Space and type BareCut."
            a.addButton(withTitle: "Keep it open")
            a.addButton(withTitle: "Quit")
            guard a.runModal() == .alertSecondButtonReturn else { return }
            Settings.knowsQuit = true
        }
        NSApp.terminate(nil)
    }

    private func makeAppMenu() {
        let bar = NSMenu(), item = NSMenuItem(), m = NSMenu()
        m.addItem(withTitle: "About BareCut", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        m.addItem(.separator())
        m.addItem(withTitle: "Hide BareCut", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        m.addItem(withTitle: "Quit BareCut", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.submenu = m; bar.addItem(item)
        NSApp.mainMenu = bar
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if phase == .idle { openMenu() }
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        switch phase {
        case .idle: return .terminateNow
        case .starting: return .terminateCancel
        case .saving: quitAfterSave = true; return .terminateLater
        case .recording: quitAfterSave = true; stopRecording(); return .terminateLater
        }
    }

    @objc private func appChanged(_ n: Notification) {
        guard let a = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication, a.processIdentifier != getpid() else { return }
        lastApp = a
    }

    /// True while BareCut is out of the Dock, so that it can show over a full-screen app.
    private var overFullScreen = false
    /// Back in the Dock once the menu, the recording, the corner preview and the video window are all gone.
    private func backToDock() {
        guard overFullScreen, phase == .idle, !menuPanel.isVisible, pickPanels.isEmpty, thumbPanel == nil, player == nil else { return }
        overFullScreen = false
        NSApp.setActivationPolicy(.regular)
    }

    /// Nothing of BareCut is open, and the mouse and keyboard have been still for half a minute.
    private var isQuiet: Bool {
        guard phase == .idle, !menuPanel.isVisible, player == nil, thumbPanel == nil, welcome == nil, NSApp.modalWindow == nil else { return false }
        let moves: [CGEventType] = [.mouseMoved, .leftMouseDown, .leftMouseDragged, .keyDown, .scrollWheel]
        return moves.allSatisfy { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0) > 30 }
    }

    /// A screen was plugged in, unplugged or moved.
    @objc private func screensChanged() {
        if phase == .idle, menuPanel.isVisible, NSScreen.screens.map(\.frame) != screensAtMenu { closeMenu() }
        guard phase == .recording else { return }
        // Some changes look like an unplugged screen for a moment, so look again after a short wait.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { [weak self] in
            guard let self, self.phase == .recording, NSScreen.with(id: self.recordedScreenID) == nil else { return }
            Log.write("the recorded screen is gone, \(NSScreen.screens.count) left")
            if let s = NSScreen.main ?? NSScreen.screens.first { self.menuScreen = s }
            self.stopRecording(because: "The screen you were recording was disconnected. The video up to that moment is saved.")
        }
    }

    // MARK: Menu

    @objc private func iconClicked() {
        switch phase {
        case .recording: stopRecording()
        case .idle: menuPanel.isVisible ? closeMenu() : openMenu()
        case .saving: stillSaving()
        case .starting: waitingForMac = false
        }
    }

    /// The icon always answers, also while a long video is being saved.
    private func stillSaving() {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = "Your video is still being saved."
        a.informativeText = "Long videos can take a moment. If nothing happens, reopen BareCut. It finishes the video when it opens."
        a.addButton(withTitle: "Wait")
        a.addButton(withTitle: "Reopen BareCut")
        if a.runModal() == .alertSecondButtonReturn, phase == .saving { Log.write("reopened while saving"); reopen(now: true) }
    }

    private func openMenu() {
        guard phase == .idle else { return }
        menuView.needsPermission = !CGPreflightScreenCaptureAccess() && Settings.askedForScreen
        let icon = statusItem.button?.window?.frame ?? .zero
        menuScreen = NSScreen.screens.first { icon.width > 0 && $0.frame.intersects(icon) } ?? NSScreen.main ?? NSScreen.screens[0]
        screensAtMenu = NSScreen.screens.map(\.frame)
        // macOS keeps the windows of a Dock app off another app's full-screen space, and jumps to the desktop instead.
        // So over a full-screen app, BareCut leaves the Dock until it is done. The Dock is hidden there anyway.
        if !overFullScreen, Windows.fullScreenApp(on: menuScreen.displayID) {
            overFullScreen = true
            NSApp.setActivationPolicy(.accessory)
            Log.write("menu over a full-screen app")
        }
        layOutMenu()
        menuPanel.orderFrontRegardless()
        showPicker()
        showCameraBeforeRecording()
        if outsideClicks == nil {
            outsideClicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                // The Mac's own camera menu must stay usable while ours is open.
                let p = NSEvent.mouseLocation
                if Windows.isSystemMenu(at: CGPoint(x: p.x, y: NSScreen.screens[0].frame.maxY - p.y)) { return }
                self?.closeMenu()
            }
        }
    }

    /// Sizes the menu to what it holds and puts it under the icon.
    private func layOutMenu() {
        menuView.rebuild()
        let size = NSSize(width: MenuView.width, height: menuView.wantedHeight)
        let icon = statusItem.button?.window?.frame ?? .zero
        let v = menuScreen.visibleFrame
        let middle = icon.width > 0 && menuScreen.frame.intersects(icon) ? icon.midX : v.maxX - 160
        let x = min(max(middle - size.width * 0.6, v.minX + 8), v.maxX - size.width - 8)
        menuPanel.setFrame(NSRect(x: x, y: v.maxY - size.height - 6, width: size.width, height: size.height), display: true)
    }

    private func refreshMenu() {
        layOutMenu()
        showCameraBeforeRecording()
    }

    /// macOS offers mic modes only while the microphone is in use, so it runs until our menu closes. Nothing is recorded.
    private func openMicMode() {
        Task { [weak self] in
            guard await AVCaptureDevice.requestAccess(for: .audio), let self, let d = Mics.current, let input = try? AVCaptureDeviceInput(device: d) else { return }
            if self.micCheck == nil {
                let s = AVCaptureSession(), out = AVCaptureAudioDataOutput()
                if s.canAddInput(input) { s.addInput(input) }
                if s.canAddOutput(out) { s.addOutput(out) }
                s.startRunning()
                self.micCheck = s
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
            AVCaptureDevice.showSystemUserInterface(.microphoneModes)
        }
    }

    private func choose(_ layout: Layout) {
        Settings.layout = layout
        refreshMenu()
    }

    private var chosenScreen: NSScreen { pickPanels.isEmpty ? menuScreen : NSScreen.with(id: chosenScreenID) ?? menuScreen }

    /// The part of the screen that will be recorded, in the Mac's own coordinates.
    private func chosenRegion() -> NSRect {
        switch Settings.mode {
        case .screen: return chosenScreen.frame
        case .area: return Settings.area.map { (NSScreen.with(id: areaScreenID) ?? menuScreen).cocoaRect(fromTopLeft: $0) } ?? menuScreen.frame
        case .window: return pickedWindow.map { windowRegion($0.frame) } ?? menuScreen.frame
        }
    }
    private func windowRegion(_ f: CGRect) -> NSRect {
        let r = NSRect(x: f.minX, y: NSScreen.screens[0].frame.maxY - f.maxY, width: f.width, height: f.height)
        let s = NSScreen.screens.first { $0.frame.contains(NSPoint(x: r.midX, y: r.midY)) } ?? menuScreen
        return r.intersection(s.frame)
    }

    /// Shows the live camera while the menu is open, so it can be placed before recording.
    private func showCameraBeforeRecording() {
        guard phase == .idle, menuPanel.isVisible else { return }
        guard Settings.layout.usesCamera else { stage.hide(); return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            guard let d = Cameras.current else { stage.hide(); return }
            stage.camera.start(d)
            stage.prepare(region: chosenRegion())
        case .notDetermined:
            Task { [weak self] in
                let ok = await AVCaptureDevice.requestAccess(for: .video)
                Log.write("camera allowed = \(ok)")
                if ok { self?.refreshMenu() }
            }
        default: stage.hide()
        }
    }

    private func closeMenu(keepCamera: Bool = false) {
        menuPanel.orderOut(nil)
        closePicker()
        if !keepCamera { stage.hide() }
        micCheck?.stopRunning(); micCheck = nil
        if let o = outsideClicks { NSEvent.removeMonitor(o); outsideClicks = nil }
    }

    private func choose(_ mode: Mode) {
        Settings.mode = mode
        pickedWindow = nil
        showPicker()
        refreshMenu()
    }

    private func chooseFolder() {
        closeMenu()
        NSApp.activate(ignoringOtherApps: true)
        let p = NSOpenPanel()
        p.canChooseDirectories = true; p.canChooseFiles = false; p.canCreateDirectories = true
        p.prompt = "Save videos here"
        if p.runModal() == .OK, let u = p.url { Settings.folder = u }
        openMenu()
    }

    private func showLast() {
        guard let u = Settings.lastVideo else { return }
        closeMenu()
        if FileManager.default.fileExists(atPath: u.path) { NSWorkspace.shared.activateFileViewerSelecting([u]) }
        else { tell("That video has been moved or deleted.", "It was saved as \(u.lastPathComponent).") }
    }

    private func openSettings(_ pane: String) {
        if let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") { NSWorkspace.shared.open(u) }
    }

    // MARK: Area and window choice

    private func closePicker() {
        pickPanels.forEach { $0.orderOut(nil) }
        pickPanels = []
    }

    private func showPicker() {
        closePicker()
        switch Settings.mode {
        case .screen:
            // With one screen there is nothing to choose. Before the first permission, the dark sheets could hide macOS's question.
            guard NSScreen.screens.count > 1, CGPreflightScreenCaptureAccess() else { return }
            chosenScreenID = NSScreen.underMouse.displayID
            for s in NSScreen.screens {
                let v = ScreenPickView(size: s.frame.size, screenID: s.displayID)
                v.lit = s.displayID == chosenScreenID
                v.onRecord = { [weak self] in self?.chosenScreenID = s.displayID; self?.recordPressed() }
                v.onAway = { [weak self] in self?.closeMenu() }
                addPicker(v, on: s)
            }
        case .area:
            let s = menuScreen, size = s.frame.size
            areaScreenID = s.displayID
            let whole = CGRect(origin: .zero, size: size)
            var r = Settings.area ?? CGRect(x: size.width * 0.15, y: size.height * 0.2, width: size.width * 0.5, height: size.height * 0.5).integral
            r = r.intersection(whole)
            if r.isNull || r.width < 80 || r.height < 60 { r = whole.insetBy(dx: size.width * 0.2, dy: size.height * 0.2).integral }
            Settings.area = r
            let v = AreaView(size: size, rect: r)
            v.onChange = { [weak self] r in Settings.area = r; self?.showCameraBeforeRecording() }
            addPicker(v, on: s)
        case .window:
            if pickedWindow == nil || Windows.info(pickedWindow!.id) == nil { pickedWindow = Windows.front() }
            let mainTop = NSScreen.screens[0].frame.maxY
            for s in NSScreen.screens {
                let v = WindowPickView(size: s.frame.size, origin: CGPoint(x: s.frame.minX, y: mainTop - s.frame.maxY))
                v.picked = pickedWindow
                v.onRecord = { [weak self] in self?.recordPressed() }
                v.onPick = { [weak self] w in
                    guard let self else { return }
                    self.pickedWindow = w
                    self.pickPanels.forEach { ($0.contentView as? WindowPickView)?.picked = w }
                    Log.write("picked \(w.app) \(w.frame), pieces: \(Windows.describe(w.pid))")
                    self.showCameraBeforeRecording()
                }
                addPicker(v, on: s)
            }
        }
    }

    /// The bright screen follows the pointer, but not in the middle of a drag.
    private func followPointerToScreen() {
        guard phase == .idle, menuPanel.isVisible, Settings.mode == .screen, !pickPanels.isEmpty, NSEvent.pressedMouseButtons == 0 else { return }
        let id = NSScreen.underMouse.displayID
        guard id != chosenScreenID else { return }
        chosenScreenID = id
        pickPanels.forEach { if let v = $0.contentView as? ScreenPickView { v.lit = v.screenID == id } }
        showCameraBeforeRecording()
    }

    private func addPicker(_ view: NSView, on s: NSScreen) {
        let p = FloatPanel(size: s.frame.size, level: .modalPanel, shadow: false)
        p.contentView = view
        p.acceptsMouseMovedEvents = true
        p.setFrame(s.frame, display: true)
        p.orderFrontRegardless()
        pickPanels.append(p)
    }

    // MARK: Record

    private func recordPressed() {
        guard phase == .idle else { return }
        guard CGPreflightScreenCaptureAccess() else {
            if menuView.needsPermission { reopen(); return }
            // The first time, macOS shows its own question.
            Settings.askedForScreen = true
            Log.write("asking macOS for screen permission")
            CGRequestScreenCaptureAccess()
            openMenu()
            return
        }
        let target: Target
        switch Settings.mode {
        case .screen: target = .screen(chosenScreen.displayID)
        case .area:
            guard let r = Settings.area else { return }
            target = .area(areaScreenID, r)
        case .window:
            guard let w = pickedWindow else {
                tell("Pick a window first.", "Click the window you want to record, then press Record.")
                return
            }
            target = .window(w.id)
        }
        guard Places.freeBytes() > 2_000_000_000 else {
            tell("Your disk is almost full.", "BareCut needs at least 2 GB free to start.")
            return
        }
        let region = chosenRegion()
        // The strip, the messages and the preview all belong on the recorded screen.
        menuScreen = NSScreen.screens.first { $0.frame.contains(NSPoint(x: region.midX, y: region.midY)) } ?? menuScreen
        recordedScreenID = menuScreen.displayID
        if NSScreen.screens.count > 1 { Log.write("\(NSScreen.screens.count) screens, recording \(menuScreen.localizedName)") }
        phase = .starting
        player?.close()
        closeMenu(keepCamera: true)
        hideThumb()
        giveBackFocus()
        Task { await begin(target, region) }
    }

    /// The person's own app gets the keyboard back before the recording starts.
    private func giveBackFocus() {
        guard NSApp.isActive, let a = lastApp, !a.isTerminated else { return }
        NSApp.yieldActivation(to: a)
        a.activate()
    }

    private func begin(_ target: Target, _ region: NSRect) async {
        do {
            var mic: AVCaptureDevice?
            if Settings.micOn {
                let ok = await AVCaptureDevice.requestAccess(for: .audio)
                if ok { mic = Mics.current }
                if mic == nil, !askToGoOnWithoutSound(blocked: !ok) { stage.hide(); phase = .idle; return }
            }
            if Settings.layout.usesCamera {
                let ok = await AVCaptureDevice.requestAccess(for: .video)
                if ok, let d = Cameras.current { stage.camera.start(d) }
                else if !askToGoOnWithoutCamera(blocked: !ok) { stage.hide(); phase = .idle; return }
            }
            stage.startRecording(region: region)
            let sheet = (NSScreen.screens.first { $0.frame.intersects(region) } ?? menuScreen).frame
            pen.clear()
            setPen(false)
            penSheet = sheet
            shrinkPenPanel()
            penPanel.orderFrontRegardless()
            placeStrip(target)
            // Our panels must exist before macOS is asked what to leave out.
            strip.prepare(canSwitch: Settings.layout.canSwitch, mic: mic != nil)
            stripPanel.alphaValue = 0.01
            stripPanel.orderFrontRegardless()
            showOutline(target)
            // One short moment, so macOS knows about the new panels.
            try? await Task.sleep(nanoseconds: 120_000_000)
            let r = Recorder(target: target, mic: mic, camera: stage.camera, scene: stage.scene, penWindowID: CGWindowID(max(0, penPanel.windowNumber)))
            r.onOverlay = { [weak self] on in self?.stage.suspend(on) }
            r.onPreview = { [weak self] picture in self?.stage.show(picture) }
            r.onRegion = { [weak self] f in guard let self else { return }; self.stage.regionMoved(self.windowRegion(f)) }
            r.onInterrupted = { [weak self] why in self?.stopRecording(because: why) }
            let before = Set(Windows.everything().map(\.id))
            try await r.start()
            guard await macIsFine(r, before) else {
                r.freeze()
                _ = try? await r.stop()
                cleanUp()
                phase = .idle
                return
            }
            r.release()
            recorder = r
            startedAt = Date(); ticks = 0
            paused = false; pausedSeconds = 0; micInUse = mic != nil; quietTicks = 0; voiceTicks = 0; micName = mic?.localizedName ?? ""
            phase = .recording
            cpuBefore = Heat.cpuSeconds; mainBefore = Work.threadNow; _ = Work.take()
            if mic != nil { Log.write("mic mode: \(AVCaptureDevice.activeMicrophoneMode.rawValue) (0 standard, 1 wide, 2 voice isolation)") }
            if Settings.layout.usesCamera {
                Log.write("effects: portrait = \(AVCaptureDevice.isPortraitEffectEnabled), studio light = \(AVCaptureDevice.isStudioLightEnabled), mac is \(Heat.mac)")
            }
            stripPanel.alphaValue = 1
            HotKeys.add(1, key: kVK_ANSI_G) { [weak self] in self?.togglePen() }
            if Settings.layout.canSwitch { HotKeys.add(2, key: kVK_ANSI_E) { [weak self] in self?.switchPictures() } }
            // While the pen is on, scrolling should still reach the app below.
            scrollWatch = NSEvent.addGlobalMonitorForEvents(matching: .scrollWheel) { [weak self] _ in if self?.penOn == true { self?.letScrollThrough() } }
            activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleDisplaySleepDisabled], reason: "Recording the screen")
        } catch {
            Log.write("could not start: \(error)")
            cleanUp()
            phase = .idle
            tell("The recording could not start.", error.localizedDescription)
        }
    }

    /// About once a month, macOS asks whether BareCut may go on seeing the screen. It asks just after the capture starts,
    /// so the video waits a moment, and waits for the answer if the question is there. Returns false when nothing should be recorded.
    private func macIsFine(_ r: Recorder, _ before: Set<CGWindowID>) async -> Bool {
        var seen = Set<CGWindowID>()
        var question: Windows.Info?
        // On the Mac where this was measured, the question came 0.3 seconds after the first picture.
        for _ in 0..<8 where question == nil {
            try? await Task.sleep(nanoseconds: 100_000_000)
            // The question grows while it opens, so each new window is measured again every time.
            for w in Windows.everything() where !before.contains(w.id) {
                let asks = Windows.isMacQuestion(w)
                if seen.insert(w.id).inserted || asks { Log.write("new window while starting: \(w.app), layer \(w.layer), \(w.frame), question = \(asks)") }
                if asks { question = w }
            }
        }
        guard let q = question else {
            if r.isGone { tell("The recording could not start.", "macOS ended it. Press Record to try again.") }
            return !r.isGone
        }
        Log.write("macOS asks about the screen, the video waits")
        let settingsApp = "com.apple.systempreferences"
        let inSettings = NSWorkspace.shared.frontmostApplication?.bundleIdentifier == settingsApp
        showNote("macOS is asking first", "Press Allow in its window. The recording starts right after that.", stay: true)
        waitingForMac = true
        let since = Date()
        while waitingForMac, !r.isGone, Date().timeIntervalSince(since) < 120, Windows.everything().contains(where: { $0.id == q.id }) {
            try? await Task.sleep(nanoseconds: 150_000_000)
        }
        let cancelled = !waitingForMac, late = Date().timeIntervalSince(since) >= 120
        waitingForMac = false
        hideNote()
        // Time for the window to fade, and for System Settings to come up if that was the answer.
        try? await Task.sleep(nanoseconds: 700_000_000)
        let settings = !inSettings && NSWorkspace.shared.frontmostApplication?.bundleIdentifier == settingsApp
        Log.write(String(format: "macOS question closed after %.1f s, cancelled = %@, settings = %@, capture ended = %@", Date().timeIntervalSince(since), "\(cancelled)", "\(settings)", "\(r.isGone)"))
        if r.isGone || late { tell("The recording did not start.", "macOS wanted an answer first. Press Record again, then press Allow.") }
        return !cancelled && !late && !settings && !r.isGone
    }

    // MARK: Pen, switch and camera while recording

    /// A clear sheet over the whole screen costs power, even when it is empty. So it is only that big while the pen is used.
    private func shrinkPenPanel() {
        penPanel.setFrame(NSRect(x: penSheet.minX, y: penSheet.minY, width: 100, height: 100), display: true)
    }

    private func setPen(_ on: Bool) {
        let was = penOn
        penOn = on
        scrollPause = 0
        if on { penPanel.setFrame(penSheet, display: true) } else if was {
            // The last lines need about 3 seconds to fade.
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.3) { [weak self] in
                guard let self, !self.penOn else { return }
                self.shrinkPenPanel()
            }
        }
        pen.active = on
        penPanel.ignoresMouseEvents = !on
        if phase == .recording { Log.write(on ? "pen on" : "pen off"); recorder?.showArrow(!on) }
        if on { HotKeys.add(3, key: kVK_Escape, parts: 0) { [weak self] in self?.setPen(false); self?.showTools() } } else { HotKeys.remove(3) }
    }
    private func togglePen() {
        guard phase == .recording else { return }
        if stage.adjusting { stage.setAdjusting(false) }
        setPen(!penOn)
        showTools()
    }
    private func letScrollThrough() {
        scrollPause = 0.7
        penPanel.ignoresMouseEvents = true
    }
    private func switchPictures() {
        guard phase == .recording, Settings.layout.canSwitch, stage.camera.latest != nil else { return }
        stage.setFlip(!stage.flip)
        Log.write("switched, camera big = \(stage.flip)")
        showTools()
    }
    private func toggleAdjust() {
        guard phase == .recording, Settings.layout.canSwitch else { return }
        setPen(false)
        stage.setAdjusting(!stage.adjusting)
        showTools()
    }
    private func togglePause() {
        guard phase == .recording else { return }
        paused.toggle()
        recorder?.setPaused(paused)
        if paused { pausedSince = Date() } else { pausedSeconds += Date().timeIntervalSince(pausedSince) }
        Log.write(paused ? "paused" : "going on")
    }
    private func showTools() {
        let near = stripPanel.frame.insetBy(dx: -70, dy: -50).contains(NSEvent.mouseLocation)
        strip.showTools(pen: penOn, flipped: stage.flip, adjusting: stage.adjusting, near: near)
    }

    private func askToGoOnWithoutCamera(blocked: Bool) -> Bool {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = blocked ? "The camera is blocked." : "No camera was found."
        a.informativeText = blocked ? "Turn on BareCut under Camera in System Settings, or record only the screen." : "Connect one, or record only the screen."
        a.addButton(withTitle: "Record only the screen")
        a.addButton(withTitle: "Cancel")
        if blocked { a.addButton(withTitle: "Open Settings") }
        let answer = a.runModal()
        if answer == .alertThirdButtonReturn { openSettings("Privacy_Camera") }
        if answer == .alertFirstButtonReturn { Settings.layout = .single; giveBackFocus(); return true }
        return false
    }

    private func askToGoOnWithoutSound(blocked: Bool) -> Bool {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = blocked ? "The microphone is blocked." : "No microphone was found."
        a.informativeText = blocked ? "Turn on BareCut under Microphone in System Settings, or record without sound." : "Connect one, or record without sound."
        a.addButton(withTitle: "Record without sound")
        a.addButton(withTitle: "Cancel")
        if blocked { a.addButton(withTitle: "Open Settings") }
        let answer = a.runModal()
        if answer == .alertThirdButtonReturn { openSettings("Privacy_Microphone") }
        if answer == .alertFirstButtonReturn { giveBackFocus(); return true }
        return false
    }

    private func placeStrip(_ target: Target) {
        var s = menuScreen
        if case .area(let id, _) = target { s = NSScreen.with(id: id) ?? s }
        let v = s.visibleFrame
        let h = StripView.height(canSwitch: Settings.layout.canSwitch)
        stripPanel.setFrame(NSRect(x: v.maxX - 54 - 12, y: v.maxY - h - 12, width: 54, height: h), display: true)
    }

    private func showOutline(_ target: Target) {
        guard case .area(let id, let r) = target, let s = NSScreen.with(id: id) else { return }
        let f = s.cocoaRect(fromTopLeft: r).insetBy(dx: -3, dy: -3)
        let p = FloatPanel(size: f.size, level: .floating, shadow: false)
        p.ignoresMouseEvents = true
        p.contentView = OutlineView(frame: NSRect(origin: .zero, size: f.size))
        p.setFrame(f, display: true)
        p.orderFrontRegardless()
        outline = p
    }

    @objc private func tick() {
        followPointerToScreen()
        backToDock()
        updates?.installIfWaiting(isQuiet: isQuiet)
        if phase == .recording {
            ticks += 1
            let until = paused ? pausedSince : Date()
            strip.show(seconds: Int(max(0, until.timeIntervalSince(startedAt) - pausedSeconds)), dotOn: ticks % 8 < 4, paused: paused)
            if micInUse, !paused, let level = recorder?.takeLevel() {
                // Warn after 5 seconds without any sound, while there is still time to fix it.
                quietTicks = level < 0.0015 ? quietTicks + 1 : 0
                // A voice that reaches the microphone well is far above this. Ten seconds without one means something is wrong.
                if level > 0.03 { voiceTicks += 1 }
                let heard = voiceTicks >= 3
                strip.show(level: level, silent: quietTicks > 40, quiet: !heard && ticks > 80)
                if heard { hideNote() } else if ticks == 80 {
                    Log.write("voice hardly heard, mic = \(micName)")
                    showNote("BareCut can hardly hear you", "If you are talking, move closer or pick another microphone. Now using: \(micName).")
                }
            }
            recorder?.followWindow()
            showTools()
            if scrollPause > 0 {
                scrollPause -= 0.125
                if scrollPause <= 0 { penPanel.ignoresMouseEvents = !penOn }
            }
            if ticks % 240 == 0 { logHeat() }
            if ticks % 40 == 0, Places.freeBytes() < 700_000_000 {
                stopRecording(because: "Your disk is almost full, so BareCut stopped and saved the video.")
            }
        }
        if let t = thumbPanel {
            if (t.contentView as? ThumbView)?.hovering != true { thumbLeft -= 0.125 }
            if thumbLeft <= 0 { hideThumb() }
        }
    }

    /// Every 30 seconds, so a warm Mac can be explained afterwards.
    private func logHeat() {
        let now = Heat.cpuSeconds
        let total = (now - cpuBefore) / 30 * 100
        let main = Work.threadNow
        var parts = Work.take()
        parts["windows"] = Double(main - mainBefore) / 1_000_000_000
        let known = parts.values.reduce(0, +) / 30 * 100
        let list = parts.sorted { $0.value > $1.value }.map { String(format: "%@ %.0f", $0.key, $0.value / 30 * 100) }.joined(separator: ", ")
        Log.write(String(format: "heat: mac is %@, BareCut used %.0f%% of one core (%@, macOS inside BareCut %.0f), portrait = %@", Heat.mac, total, list, max(0, total - known), AVCaptureDevice.isPortraitEffectEnabled ? "on" : "off"))
        cpuBefore = now; mainBefore = main
    }

    private func showNote(_ title: String, _ text: String, stay: Bool = false) {
        hideNote()
        let v = NoteView(title, text)
        let p = FloatPanel(size: v.frame.size, level: .statusBar)
        p.contentView = v
        p.ignoresMouseEvents = true
        let s = stripPanel.frame, w = v.frame.width
        let room = (stripPanel.screen ?? NSScreen.main)?.visibleFrame ?? .zero
        p.setFrameOrigin(NSPoint(x: s.midX > room.midX ? s.minX - w - 10 : s.maxX + 10, y: s.maxY - v.frame.height))
        p.orderFrontRegardless()
        note = p
        if stay { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 9) { [weak self, weak p] in
            if let self, let p, self.note === p { self.hideNote() }
        }
    }
    private func hideNote() { note?.orderOut(nil); note = nil }

    private func cleanUp() {
        HotKeys.removeAll()
        if let w = scrollWatch { NSEvent.removeMonitor(w); scrollWatch = nil }
        setPen(false)
        penPanel.orderOut(nil)
        stage.hide()
        stripPanel.orderOut(nil)
        outline?.orderOut(nil); outline = nil
        hideNote()
        recorder = nil
        statusItem.button?.image = Look.barIcon(dotVisible: true)
        if let a = activity { ProcessInfo.processInfo.endActivity(a); activity = nil }
    }

    private func stopRecording(because why: String? = nil) {
        guard phase == .recording, let r = recorder else { return }
        phase = .saving
        Log.write("stop pressed" + (why.map { ", reason: \($0)" } ?? ""))
        r.freeze()
        cleanUp()
        Task {
            do {
                let working = try await r.stop()
                let wanted = Settings.folder
                let url = try await Saver.save(working, to: wanted)
                Settings.lastVideo = url
                phase = .idle
                if quitAfterSave { NSApp.reply(toApplicationShouldTerminate: true); return }
                await showThumb(url)
                updates?.recordingEnded()
                if !Settings.askedAboutLogin {
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    if phase == .idle { askAboutLogin() }
                }
                if url.deletingLastPathComponent().path != wanted.path {
                    tell("Saved in Movies instead.", "BareCut could not save to \(wanted.lastPathComponent). Check its permission in System Settings, under Files and Folders.")
                } else if let why { tell("Recording stopped.", why) }
            } catch {
                phase = .idle
                Log.write("could not save: \(error)")
                tell("The video could not be saved.", "\(error.localizedDescription) BareCut will try again the next time it opens.")
                if quitAfterSave { NSApp.reply(toApplicationShouldTerminate: true) } else { updates?.recordingEnded() }
            }
        }
    }

    // MARK: Preview

    private func showThumb(_ url: URL) async {
        let g = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        g.appliesPreferredTrackTransform = true
        g.maximumSize = CGSize(width: 480, height: 480)
        guard let pic = try? await g.image(at: .zero).image else { return }
        hideThumb()
        let ratio = CGFloat(pic.height) / CGFloat(max(pic.width, 1))
        var size = NSSize(width: 220, height: (220 * ratio).rounded())
        if size.height > 220 { size = NSSize(width: max(60, (220 / ratio).rounded()), height: 220) }
        let v = ThumbView(url: url, image: NSImage(cgImage: pic, size: size), size: size)
        v.onOpen = { [weak self] in self?.hideThumb(); self?.openPlayer(url, NSSize(width: pic.width, height: pic.height)) }
        v.onDelete = { [weak self] in self?.hideThumb(); self?.moveToTrash(url) }
        v.onDone = { [weak self] in self?.hideThumb() }
        let p = FloatPanel(size: size, level: .statusBar)
        p.contentView = v
        let f = menuScreen.visibleFrame
        p.setFrame(NSRect(x: f.maxX - size.width - 16, y: f.minY + 16, width: size.width, height: size.height), display: true)
        p.orderFrontRegardless()
        thumbPanel = p
        thumbLeft = 10
    }

    private func openPlayer(_ url: URL, _ picture: NSSize) {
        player?.close()
        let w = PlayerWindow(url: url, picture: picture)
        w.onClose = { [weak self, weak w] in if self?.player === w { self?.player = nil } }
        player = w
        w.show()
    }

    private func moveToTrash(_ url: URL) {
        do {
            try FileManager.default.trashItem(at: url, resultingItemURL: nil)
            if Settings.lastVideo == url { Settings.lastVideo = nil }
        } catch { tell("The video could not be deleted.", error.localizedDescription) }
    }

    private func hideThumb() {
        thumbPanel?.orderOut(nil)
        thumbPanel = nil
    }

    // MARK: Helpers

    private func tell(_ title: String, _ text: String) {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = title; a.informativeText = text
        a.runModal()
    }

    private func reopen(now: Bool = false) {
        let c = NSWorkspace.OpenConfiguration()
        c.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: c) { _, _ in
            DispatchQueue.main.async { if now { exit(0) } else { NSApp.terminate(nil) } }
        }
    }
}
