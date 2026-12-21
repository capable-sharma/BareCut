import AppKit
import AVFoundation

/// The first time BareCut opens on a Mac: one small window that asks for the camera, the microphone and the screen,
/// one after another, with a tick as each is allowed. People who used BareCut before never see it.
@MainActor
final class Welcome: NSObject, NSWindowDelegate {
    private enum Step: Int, CaseIterable { case camera, microphone, screen }
    private enum State { case open, allowed, refused, waiting }

    /// Only on a Mac where BareCut has never asked anything before.
    static var isNeeded: Bool { !Settings.welcomed && !Settings.askedAboutLogin }

    private let window: NSWindow
    private var buttons: [NSButton] = []
    private var marks: [NSTextField] = []
    private var start: NSButton!
    private var watch: Timer?
    private var checking = false
    private var finished = false
    private let onDone: () -> Void
    private let onReopen: () -> Void

    init(onDone: @escaping () -> Void, onReopen: @escaping () -> Void) {
        self.onDone = onDone
        self.onReopen = onReopen
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 460, height: 404), styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        super.init()
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        window.delegate = self
        build()
        refresh()
    }

    func show() {
        Log.write("welcome window shown")
        NSApp.activate(ignoringOtherApps: true)
        window.center()
        window.makeKeyAndOrderFront(nil)
        // The screen permission only shows in a new copy of the app, so a small helper checks it.
        watch = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkScreen() }
        }
    }

    var isVisible: Bool { window.isVisible }

    // MARK: Layout

    private func build() {
        let v = FlippedView(frame: NSRect(x: 0, y: 0, width: 460, height: 404))
        window.contentView = v
        let logo = NSImageView(frame: NSRect(x: 32, y: 40, width: 40, height: 40))
        logo.image = Welcome.logo()
        v.addSubview(logo)
        v.addSubview(label("Welcome to BareCut", NSRect(x: 84, y: 40, width: 340, height: 26), size: 21, weight: .bold))
        v.addSubview(label("Say yes three times, and you are ready to record.", NSRect(x: 84, y: 66, width: 350, height: 18), size: 13, color: .secondaryLabelColor))
        let rows: [(String, String)] = [
            ("Camera", "So you can be in the video."),
            ("Microphone", "So people hear you."),
            ("Screen recording", "Your Mac opens System Settings for this one. Turn BareCut on there, and BareCut opens again by itself."),
        ]
        var y: CGFloat = 112
        for (i, row) in rows.enumerated() {
            let tall: CGFloat = i == 2 ? 70 : 52
            v.addSubview(label(row.0, NSRect(x: 32, y: y, width: 260, height: 20), size: 14, weight: .semibold))
            let d = label(row.1, NSRect(x: 32, y: y + 21, width: 270, height: tall - 22), size: 12, color: .secondaryLabelColor)
            d.maximumNumberOfLines = 3; d.lineBreakMode = .byWordWrapping
            v.addSubview(d)
            let b = NSButton(title: "Allow", target: self, action: #selector(allow(_:)))
            b.bezelStyle = .rounded; b.tag = i
            b.frame = NSRect(x: 318, y: y + 2, width: 112, height: 30)
            v.addSubview(b); buttons.append(b)
            let m = label("", NSRect(x: 318, y: y + 8, width: 112, height: 20), size: 13, weight: .semibold, align: .center)
            v.addSubview(m); marks.append(m)
            y += tall + 6
            if i < 2 {
                let line = NSBox(frame: NSRect(x: 32, y: y - 4, width: 398, height: 1)); line.boxType = .separator
                v.addSubview(line)
            }
        }
        let skip = NSButton(title: "Not now", target: self, action: #selector(skip))
        skip.bezelStyle = .rounded
        skip.frame = NSRect(x: 196, y: 348, width: 100, height: 32)
        v.addSubview(skip)
        start = NSButton(title: "Start", target: self, action: #selector(done))
        start.bezelStyle = .rounded; start.keyEquivalent = "\r"
        start.frame = NSRect(x: 304, y: 348, width: 126, height: 32)
        v.addSubview(start)
    }

    private func label(_ text: String, _ frame: NSRect, size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor = .labelColor, align: NSTextAlignment = .left) -> NSTextField {
        let l = NSTextField(wrappingLabelWithString: text)
        l.frame = frame
        l.font = .systemFont(ofSize: size, weight: weight)
        l.textColor = color
        l.alignment = align
        return l
    }

    static func logo() -> NSImage {
        NSImage(size: NSSize(width: 40, height: 40), flipped: false) { r in
            NSColor.black.setFill(); NSBezierPath(roundedRect: r, xRadius: 9, yRadius: 9).fill()
            let ring = NSBezierPath(ovalIn: r.insetBy(dx: 8, dy: 8)); ring.lineWidth = 2.4
            NSColor.white.setStroke(); ring.stroke()
            Look.red.setFill(); NSBezierPath(ovalIn: r.insetBy(dx: 13.5, dy: 13.5)).fill()
            return true
        }
    }

    // MARK: State

    private func state(_ s: Step) -> State {
        switch s {
        case .camera: return state(AVCaptureDevice.authorizationStatus(for: .video))
        case .microphone: return state(AVCaptureDevice.authorizationStatus(for: .audio))
        case .screen:
            if CGPreflightScreenCaptureAccess() { return .allowed }
            return Settings.askedForScreen ? .waiting : .open
        }
    }
    private func state(_ a: AVAuthorizationStatus) -> State {
        switch a {
        case .authorized: return .allowed
        case .notDetermined: return .open
        default: return .refused
        }
    }

    /// One step at a time: only the first open step has a working button.
    private func refresh() {
        var turn = true
        for s in Step.allCases {
            let st = state(s), b = buttons[s.rawValue], m = marks[s.rawValue]
            m.stringValue = st == .allowed ? "✓ Allowed" : ""
            m.textColor = .systemGreen
            b.isHidden = st == .allowed
            switch st {
            case .allowed: break
            case .open: b.title = "Allow"; b.isEnabled = turn; turn = false
            case .refused, .waiting: b.title = "Open Settings"; b.isEnabled = true; turn = false
            }
        }
        let all = Step.allCases.allSatisfy { state($0) == .allowed }
        start.title = all ? "Start recording" : "Start"
        start.isEnabled = true
    }

    @objc private func allow(_ sender: NSButton) {
        guard let s = Step(rawValue: sender.tag) else { return }
        let st = state(s)
        if st == .refused || st == .waiting {
            openSettings(s)
            return
        }
        switch s {
        case .camera, .microphone:
            let kind: AVMediaType = s == .camera ? .video : .audio
            Task { [weak self] in
                let ok = await AVCaptureDevice.requestAccess(for: kind)
                Log.write("welcome: \(kind == .video ? "camera" : "microphone") allowed = \(ok)")
                self?.refresh()
            }
        case .screen:
            Settings.askedForScreen = true
            Log.write("welcome: asking macOS for screen permission")
            CGRequestScreenCaptureAccess()
            refresh()
        }
    }

    private func openSettings(_ s: Step) {
        let pane = s == .camera ? "Privacy_Camera" : s == .microphone ? "Privacy_Microphone" : "Privacy_ScreenCapture"
        if let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") { NSWorkspace.shared.open(u) }
    }

    /// When the screen is allowed in System Settings, this copy of BareCut cannot see it yet. A fresh copy of BareCut can,
    /// so BareCut starts itself once with --screen-check, and opens again as soon as the answer is yes.
    private func checkScreen() {
        guard !finished, !checking, Settings.askedForScreen, !CGPreflightScreenCaptureAccess() else { return }
        checking = true
        let path = Bundle.main.executablePath ?? ""
        DispatchQueue.global().async { [weak self] in
            let yes = Welcome.freshCopySaysYes(path)
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.checked(yes) } }
        }
    }

    private func checked(_ yes: Bool) {
        checking = false
        guard yes, !finished else { return }
        Log.write("welcome: screen allowed, opening again")
        watch?.invalidate()
        onReopen()
    }

    nonisolated private static func freshCopySaysYes(_ path: String) -> Bool {
        let p = Process(), out = Pipe()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = ["--screen-check"]
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return false }
        p.waitUntilExit()
        return String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?.contains("yes") ?? false
    }

    // MARK: Leaving

    @objc private func skip() { finish("skipped") }
    @objc private func done() { finish("done") }
    func windowWillClose(_ notification: Notification) { finish("closed") }

    private func finish(_ how: String) {
        guard !finished else { return }
        finished = true
        watch?.invalidate()
        Settings.welcomed = true
        Log.write("welcome \(how): camera \(state(.camera)), microphone \(state(.microphone)), screen \(state(.screen))")
        window.delegate = nil
        window.orderOut(nil)
        onDone()
    }
}

/// When BareCut was opened straight from the download, it offers to put itself into Applications and opens that copy.
@MainActor
enum Mover {
    static func run() {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.icon = Welcome.logo()
        a.messageText = "Move BareCut to Applications?"
        a.informativeText = "BareCut works from your Applications folder. It copies itself there and opens again."
        a.addButton(withTitle: "Move to Applications")
        a.addButton(withTitle: "Quit")
        guard a.runModal() == .alertFirstButtonReturn else { exit(0) }

        let fm = FileManager.default
        var folder = URL(fileURLWithPath: "/Applications", isDirectory: true)
        if !fm.isWritableFile(atPath: folder.path) {
            folder = fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true)
            try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        let target = folder.appendingPathComponent("BareCut.app")
        do {
            if fm.fileExists(atPath: target.path) {
                // An older BareCut is closed and goes to the Trash, so nothing is lost.
                for app in NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "app.barecut.mac")
                where app != NSRunningApplication.current && app.bundleURL?.standardizedFileURL == target.standardizedFileURL {
                    app.terminate()
                }
                Thread.sleep(forTimeInterval: 1)
                try fm.trashItem(at: target, resultingItemURL: nil)
            }
            try fm.copyItem(at: Bundle.main.bundleURL, to: target)
        } catch {
            Log.write("move to Applications failed: \(error.localizedDescription)")
            let b = NSAlert()
            b.messageText = "BareCut could not move itself."
            b.informativeText = "Drag BareCut into your Applications folder, then open it from there."
            b.runModal()
            exit(0)
        }
        // A downloaded app carries a mark that makes macOS check it again. This copy was already allowed, so the mark goes.
        let x = Process()
        x.executableURL = URL(fileURLWithPath: "/usr/bin/xattr")
        x.arguments = ["-dr", "com.apple.quarantine", target.path]
        try? x.run(); x.waitUntilExit()
        Log.write("moved to \(target.path)")
        let c = NSWorkspace.OpenConfiguration()
        c.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: target, configuration: c) { _, error in
            if let error { Log.write("could not open the moved copy: \(error.localizedDescription)") }
            DispatchQueue.main.async { exit(0) }
        }
    }
}
