import AppKit

enum Look {
    static let red = NSColor(srgbRed: 1, green: 0x3B / 255, blue: 0x30 / 255, alpha: 1)
    static let dark = NSColor(srgbRed: 0x1E / 255, green: 0x20 / 255, blue: 0x22 / 255, alpha: 1)
    static let tile = NSColor(white: 1, alpha: 0.16)
    static let quiet = NSColor(white: 1, alpha: 0.72)

    /// The BareCut mark: a solid red circle inside a ring. The ring follows the menu bar's light or dark look.
    static func barIcon(dotVisible: Bool) -> NSImage {
        let img = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { r in
            let ring = NSBezierPath(ovalIn: r.insetBy(dx: 1.75, dy: 1.75)); ring.lineWidth = 1.5
            NSColor.labelColor.setStroke(); ring.stroke()
            red.withAlphaComponent(dotVisible ? 1 : 0.25).setFill()
            NSBezierPath(ovalIn: r.insetBy(dx: 4.5, dy: 4.5)).fill()
            return true
        }
        img.isTemplate = false
        img.accessibilityDescription = "BareCut"
        return img
    }

    /// Small pictures of the four layouts. The camera is the red part.
    static func layoutIcon(_ l: Layout) -> NSImage {
        NSImage(size: NSSize(width: 32, height: 22), flipped: true) { r in
            let b = r.insetBy(dx: 1.5, dy: 1.5)
            let frame = NSBezierPath(roundedRect: b, xRadius: 3, yRadius: 3)
            NSColor(white: 1, alpha: 0.35).setFill(); frame.fill()
            red.setFill()
            switch l {
            case .round: NSBezierPath(ovalIn: NSRect(x: 20, y: 10.5, width: 8, height: 8)).fill()
            case .box: NSBezierPath(rect: NSRect(x: 18, y: 11.5, width: 10, height: 7)).fill()
            case .split: NSBezierPath(rect: NSRect(x: 21, y: 2, width: 9, height: 18)).fill()
            case .single: break
            case .camera: frame.fill()
            }
            NSColor.white.setStroke(); frame.lineWidth = 1.5; frame.stroke()
            return true
        }
    }
}

/// A panel that floats above everything, full-screen apps too, and never takes typing away from the app in use.
final class FloatPanel: NSPanel {
    init(size: NSSize, level: NSWindow.Level, shadow: Bool = true) {
        super.init(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = shadow
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        self.level = level
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

class FlippedView: NSView {
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// A simple button that reacts to the first click, even when BareCut is not the active app.
final class TapView: FlippedView {
    var onTap: (() -> Void)?
    var fill: NSColor { didSet { needsDisplay = true } }
    private var hover = false { didSet { needsDisplay = true } }
    private let radius: CGFloat

    init(frame: NSRect, fill: NSColor, radius: CGFloat, name: String) {
        self.fill = fill; self.radius = radius
        super.init(frame: frame)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(name)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil))
    }
    required init?(coder: NSCoder) { nil }
    override func draw(_ dirtyRect: NSRect) {
        let p = NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius)
        fill.setFill(); p.fill()
        if hover { NSColor(white: 1, alpha: 0.10).setFill(); p.fill() }
    }
    override func hitTest(_ point: NSPoint) -> NSView? { super.hitTest(point) == nil ? nil : self }
    override func mouseEntered(with event: NSEvent) { hover = true }
    override func mouseExited(with event: NSEvent) { hover = false }
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)) { onTap?() }
    }
    override func accessibilityPerformPress() -> Bool { onTap?(); return true }
}

func makeLabel(_ text: String, _ frame: NSRect, size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor = .white, align: NSTextAlignment = .left) -> NSTextField {
    let l = NSTextField(labelWithString: text)
    l.frame = frame
    l.font = .systemFont(ofSize: size, weight: weight)
    l.textColor = color
    l.alignment = align
    l.lineBreakMode = .byTruncatingTail
    return l
}

// MARK: - The menu under the top bar icon

final class MenuView: FlippedView {
    var onMode: ((Mode) -> Void)?
    var onLayout: ((Layout) -> Void)?
    var onCamera: (() -> Void)?
    var onEffects: (() -> Void)?
    var onMicMode: (() -> Void)?
    var onRecord: (() -> Void)?
    var onShowLast: (() -> Void)?
    var onOpenSettings: (() -> Void)?
    var onChooseFolder: (() -> Void)?
    var onQuit: (() -> Void)?
    var onUpdates: (() -> Void)?
    var needsPermission = false
    static let width: CGFloat = 300

    private(set) var wantedHeight: CGFloat = 266

    override func draw(_ dirtyRect: NSRect) {
        Look.dark.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 14, yRadius: 14).fill()
    }

    func rebuild() {
        subviews.forEach { $0.removeFromSuperview() }
        let pad: CGFloat = 12, inner = Self.width - 24
        var y: CGFloat = 12
        addSubview(makeLabel("Record", NSRect(x: pad + 2, y: y, width: inner, height: 16), size: 12, color: Look.quiet))
        y += 22
        let items: [(Mode, String, String)] = [(.screen, "Full screen", "rectangle.inset.filled"), (.window, "Window", "macwindow"), (.area, "Area", "rectangle.dashed")]
        let tw = (inner - 12) / 3
        for (i, item) in items.enumerated() {
            let on = Settings.mode == item.0
            let t = TapView(frame: NSRect(x: pad + CGFloat(i) * (tw + 6), y: y, width: tw, height: 62), fill: on ? Look.tile.withAlphaComponent(0.26) : .clear, radius: 9, name: item.1)
            let pic = NSImageView(frame: NSRect(x: 0, y: 10, width: tw, height: 24))
            pic.image = NSImage(systemSymbolName: item.2, accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: 18, weight: .regular))
            pic.contentTintColor = .white
            t.addSubview(pic)
            t.addSubview(makeLabel(item.1, NSRect(x: 0, y: 38, width: tw, height: 16), size: 12, color: .white, align: .center))
            t.onTap = { [weak self] in self?.onMode?(item.0) }
            addSubview(t)
        }
        y += 70
        addSubview(makeLabel("Layout", NSRect(x: pad + 2, y: y, width: inner, height: 16), size: 12, color: Look.quiet))
        y += 22
        // Two short rows: with the screen and camera together, then one of them alone.
        let rows: [[(Layout, String)]] = [[(.round, "Round"), (.box, "Square"), (.split, "Side by side")], [(.single, "Screen only"), (.camera, "Camera only")]]
        for kinds in rows {
            let lw = (inner - 6 * CGFloat(kinds.count - 1)) / CGFloat(kinds.count)
            for (i, kind) in kinds.enumerated() {
                let t = TapView(frame: NSRect(x: pad + CGFloat(i) * (lw + 6), y: y, width: lw, height: 56), fill: Settings.layout == kind.0 ? Look.tile.withAlphaComponent(0.26) : .clear, radius: 9, name: "Layout: " + kind.1)
                let pic = NSImageView(frame: NSRect(x: 0, y: 8, width: lw, height: 22))
                pic.image = Look.layoutIcon(kind.0)
                t.addSubview(pic)
                t.addSubview(makeLabel(kind.1, NSRect(x: 0, y: 34, width: lw, height: 16), size: 12, color: .white, align: .center))
                t.onTap = { [weak self] in self?.onLayout?(kind.0) }
                addSubview(t)
            }
            y += 60
        }
        y += 6
        if Settings.layout.usesCamera {
            y = row("Camera", Cameras.current?.localizedName ?? "None found", y) { [weak self] v in self?.cameraMenu(v) }
        }
        let micName = Settings.micOn ? (Mics.current?.localizedName ?? "None found") : "Off"
        y = row("Microphone", micName, y) { [weak self] v in self?.micMenu(v) }
        y = row("System sound", Settings.macSound ? "On" : "Off", y) { [weak self] _ in Settings.macSound.toggle(); self?.rebuild() }
        y = row("Save to", Settings.folder.lastPathComponent, y) { [weak self] v in self?.folderMenu(v) }
        y += 4
        if needsPermission {
            let note = makeLabel("First, allow BareCut under Screen Recording in System Settings. Then reopen it.", NSRect(x: pad + 2, y: y, width: inner - 4, height: 34), size: 12, color: .white)
            note.maximumNumberOfLines = 2
            note.lineBreakMode = .byWordWrapping
            note.cell?.wraps = true
            addSubview(note)
            y += 40
            let half = (inner - 8) / 2
            let a = TapView(frame: NSRect(x: pad, y: y, width: half, height: 42), fill: Look.tile, radius: 10, name: "Open Settings")
            a.addSubview(makeLabel("Open Settings", NSRect(x: 0, y: 12, width: half, height: 18), size: 13, weight: .semibold, align: .center))
            a.onTap = { [weak self] in self?.onOpenSettings?() }
            let b = TapView(frame: NSRect(x: pad + half + 8, y: y, width: half, height: 42), fill: Look.red, radius: 10, name: "Reopen BareCut")
            b.addSubview(makeLabel("Reopen", NSRect(x: 0, y: 12, width: half, height: 18), size: 13, weight: .semibold, align: .center))
            b.onTap = { [weak self] in self?.onRecord?() }
            addSubview(a); addSubview(b)
            y += 52
        } else {
            let r = TapView(frame: NSRect(x: pad, y: y, width: inner, height: 42), fill: Look.red, radius: 10, name: "Record")
            r.addSubview(makeLabel("●  Record", NSRect(x: 0, y: 11, width: inner, height: 20), size: 14, weight: .semibold, align: .center))
            r.onTap = { [weak self] in self?.onRecord?() }
            addSubview(r)
            y += 50
        }
        let last = TapView(frame: NSRect(x: pad, y: y, width: 120, height: 24), fill: .clear, radius: 6, name: "Show last video")
        last.addSubview(makeLabel("Show last video", NSRect(x: 4, y: 4, width: 114, height: 16), size: 12, color: Look.quiet))
        last.onTap = { [weak self] in self?.onShowLast?() }
        last.isHidden = Settings.lastVideo == nil
        let quit = TapView(frame: NSRect(x: Self.width - pad - 50, y: y, width: 50, height: 24), fill: .clear, radius: 6, name: "More choices")
        quit.addSubview(makeLabel("More ›", NSRect(x: 0, y: 4, width: 46, height: 16), size: 12, color: Look.quiet, align: .right))
        quit.onTap = { [weak self, weak quit] in if let quit { self?.moreMenu(quit) } }
        addSubview(last); addSubview(quit)
        y += 34
        wantedHeight = y
        frame.size = NSSize(width: Self.width, height: y)
        needsDisplay = true
    }

    private func row(_ title: String, _ value: String, _ y: CGFloat, _ tap: @escaping (NSView) -> Void) -> CGFloat {
        let t = TapView(frame: NSRect(x: 12, y: y, width: Self.width - 24, height: 32), fill: .clear, radius: 8, name: "\(title): \(value)")
        t.addSubview(makeLabel(title, NSRect(x: 4, y: 8, width: 90, height: 17), size: 13))
        t.addSubview(makeLabel(value + "  ›", NSRect(x: 96, y: 8, width: Self.width - 24 - 100, height: 17), size: 13, color: Look.quiet, align: .right))
        t.onTap = { [weak t] in if let t { tap(t) } }
        addSubview(t)
        return y + 34
    }

    private func moreMenu(_ view: NSView) {
        let m = NSMenu()
        m.autoenablesItems = false
        let title = NSMenuItem(title: "Video size", action: nil, keyEquivalent: "")
        title.isEnabled = false
        m.addItem(title)
        for s in VideoSize.allCases {
            let i = NSMenuItem(title: s.title, action: #selector(pickSize(_:)), keyEquivalent: "")
            i.target = self; i.representedObject = s.rawValue; i.state = Settings.videoSize == s ? .on : .off
            m.addItem(i)
        }
        m.addItem(.separator())
        let l = NSMenuItem(title: "Open when the Mac starts", action: #selector(toggleLogin), keyEquivalent: "")
        l.target = self; l.state = AtLogin.isOn ? .on : .off
        m.addItem(l)
        m.addItem(.separator())
        let v = NSMenuItem(title: "BareCut \(Updates.version)", action: nil, keyEquivalent: "")
        v.isEnabled = false; m.addItem(v)
        if onUpdates != nil {
            let u = NSMenuItem(title: "Check for updates…", action: #selector(checkUpdates), keyEquivalent: "")
            u.target = self; m.addItem(u)
        }
        let q = NSMenuItem(title: "Quit BareCut", action: #selector(quitNow), keyEquivalent: "")
        q.target = self; m.addItem(q)
        m.popUp(positioning: nil, at: NSPoint(x: 0, y: 26), in: view)
    }
    @objc private func pickSize(_ i: NSMenuItem) { if let r = i.representedObject as? String, let s = VideoSize(rawValue: r) { Settings.videoSize = s } }
    @objc private func toggleLogin() { AtLogin.set(!AtLogin.isOn) }
    @objc private func quitNow() { onQuit?() }
    @objc private func checkUpdates() { onUpdates?() }

    private func cameraMenu(_ view: NSView) {
        let m = NSMenu()
        m.autoenablesItems = false
        for d in Cameras.all {
            let i = NSMenuItem(title: d.localizedName, action: #selector(pickCamera(_:)), keyEquivalent: "")
            i.target = self; i.representedObject = d.uniqueID
            i.state = d.uniqueID == Cameras.current?.uniqueID ? .on : .off
            m.addItem(i)
        }
        if m.items.isEmpty { m.addItem(withTitle: "No camera found", action: nil, keyEquivalent: "").isEnabled = false }
        m.addItem(.separator())
        m.addItem(withTitle: "Camera effects…", action: #selector(openEffects), keyEquivalent: "").target = self
        m.popUp(positioning: nil, at: NSPoint(x: 120, y: 30), in: view)
    }
    @objc private func openEffects() { onEffects?() }
    @objc private func openMicMode() { onMicMode?() }
    @objc private func pickCamera(_ item: NSMenuItem) {
        if let id = item.representedObject as? String { Settings.cameraID = id }
        onCamera?()
    }

    private func micMenu(_ view: NSView) {
        let m = NSMenu()
        m.autoenablesItems = false
        for d in Mics.all {
            let i = NSMenuItem(title: d.localizedName, action: #selector(pickMic(_:)), keyEquivalent: "")
            i.target = self; i.representedObject = d.uniqueID
            i.state = Settings.micOn && d.uniqueID == Mics.current?.uniqueID ? .on : .off
            m.addItem(i)
        }
        m.addItem(.separator())
        let off = NSMenuItem(title: "Off", action: #selector(pickMic(_:)), keyEquivalent: "")
        off.target = self; off.state = Settings.micOn ? .off : .on
        m.addItem(off)
        m.addItem(.separator())
        m.addItem(withTitle: "Mic mode…", action: #selector(openMicMode), keyEquivalent: "").target = self
        m.popUp(positioning: nil, at: NSPoint(x: 120, y: 30), in: view)
    }
    @objc private func pickMic(_ item: NSMenuItem) {
        if let id = item.representedObject as? String { Settings.micOn = true; Settings.micID = id } else { Settings.micOn = false }
        rebuild()
    }

    private func folderMenu(_ view: NSView) {
        let m = NSMenu()
        m.autoenablesItems = false
        for u in [Places.desktop, Places.movies, Places.downloads] {
            let i = NSMenuItem(title: u.lastPathComponent, action: #selector(pickFolder(_:)), keyEquivalent: "")
            i.target = self; i.representedObject = u
            i.state = u.path == Settings.folder.path ? .on : .off
            m.addItem(i)
        }
        m.addItem(.separator())
        let other = NSMenuItem(title: "Other folder…", action: #selector(otherFolder), keyEquivalent: "")
        other.target = self
        m.addItem(other)
        m.popUp(positioning: nil, at: NSPoint(x: 120, y: 30), in: view)
    }
    @objc private func pickFolder(_ item: NSMenuItem) {
        if let u = item.representedObject as? URL { Settings.folder = u }
        rebuild()
    }
    @objc private func otherFolder() { onChooseFolder?() }
}

// MARK: - The thin strip at the top right while recording

/// A short message next to the buttons. It never shows in the video.
final class NoteView: FlippedView {
    init(_ title: String, _ text: String) {
        super.init(frame: NSRect(x: 0, y: 0, width: 270, height: 84))
        addSubview(makeLabel(title, NSRect(x: 14, y: 11, width: 242, height: 18), size: 13, weight: .semibold))
        let t = NSTextField(wrappingLabelWithString: text)
        t.frame = NSRect(x: 14, y: 31, width: 242, height: 44)
        t.font = .systemFont(ofSize: 12)
        t.textColor = Look.quiet
        addSubview(t)
    }
    required init?(coder: NSCoder) { nil }
    override func draw(_ dirtyRect: NSRect) {
        Look.dark.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 14, yRadius: 14).fill()
    }
}

final class StripView: FlippedView {
    var onStop: (() -> Void)?
    var onPause: (() -> Void)?
    var onPen: (() -> Void)?
    var onSwitch: (() -> Void)?
    var onAdjust: (() -> Void)?
    private static let top: CGFloat = 142
    /// The strip is shorter when there is nothing to switch.
    static func height(canSwitch: Bool) -> CGFloat { top + 6 + (canSwitch ? 172 : 66) }

    private let dot = NSView(frame: NSRect(x: 21, y: 13, width: 12, height: 12))
    private let time = makeLabel("0:00", NSRect(x: 0, y: 29, width: 54, height: 16), size: 12, weight: .semibold, align: .center)
    private let levelTrack = NSView(frame: NSRect(x: 12, y: 48, width: 30, height: 3))
    private let levelBar = NSView(frame: NSRect(x: 12, y: 48, width: 0, height: 3))
    private let noSound = makeLabel("No sound", NSRect(x: 0, y: 44, width: 54, height: 12), size: 9, weight: .semibold, color: .systemOrange, align: .center)
    private let pausePicture = NSImageView(frame: NSRect(x: 4, y: 4, width: 20, height: 20))
    private let tools = ToolsView(frame: NSRect(x: 0, y: StripView.top + 6, width: 54, height: 172))

    /// Holds the pen, the switch and the camera button. It fades until the pointer comes near.
    private final class ToolsView: FlippedView {
        var pen: TapView!, change: TapView!, adjust: TapView!
        let penKeys = makeLabel("", NSRect(x: 0, y: 49, width: 54, height: 13), size: 9.5, align: .center)
        let changeKeys = makeLabel("", NSRect(x: 0, y: 107, width: 54, height: 13), size: 9.5, align: .center)
        override init(frame: NSRect) {
            super.init(frame: frame)
            pen = tool(7, ["pencil.tip", "pencil"], "Neon pen")
            change = tool(65, ["rectangle.2.swap", "arrow.triangle.2.circlepath"], "Switch screen and camera")
            adjust = tool(123, ["person.crop.circle", "video"], "Move or resize the camera")
            addSubview(penKeys); addSubview(changeKeys)
        }
        required init?(coder: NSCoder) { nil }
        private func tool(_ y: CGFloat, _ symbols: [String], _ name: String) -> TapView {
            let t = TapView(frame: NSRect(x: 7, y: y, width: 40, height: 40), fill: Look.tile, radius: 20, name: name)
            let pic = NSImageView(frame: NSRect(x: 8, y: 8, width: 24, height: 24))
            pic.image = symbols.lazy.compactMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil) }.first?.withSymbolConfiguration(.init(pointSize: 16, weight: .medium))
            pic.contentTintColor = .white
            t.addSubview(pic)
            t.toolTip = name
            addSubview(t)
            return t
        }
        override func draw(_ dirtyRect: NSRect) {
            Look.dark.setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 27, yRadius: 27).fill()
        }
    }

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: 54, height: Self.height(canSwitch: true)))
        for (v, c, r) in [(dot, Look.red, 6.0), (levelTrack, NSColor(white: 1, alpha: 0.2), 1.5), (levelBar, NSColor.systemGreen, 1.5)] {
            v.wantsLayer = true
            v.layer?.backgroundColor = c.cgColor
            v.layer?.cornerRadius = CGFloat(r)
            addSubview(v)
        }
        time.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        addSubview(time); addSubview(noSound)
        let stop = TapView(frame: NSRect(x: 7, y: 59, width: 40, height: 40), fill: .white, radius: 20, name: "Stop recording")
        let hole = NSView(frame: NSRect(x: 3, y: 3, width: 34, height: 34))
        hole.wantsLayer = true; hole.layer?.backgroundColor = Look.dark.cgColor; hole.layer?.cornerRadius = 17
        let square = NSView(frame: NSRect(x: 12, y: 12, width: 16, height: 16))
        square.wantsLayer = true; square.layer?.backgroundColor = Look.red.cgColor; square.layer?.cornerRadius = 4
        stop.addSubview(hole); stop.addSubview(square)
        stop.toolTip = "Stop"
        stop.onTap = { [weak self] in self?.onStop?() }
        let pause = TapView(frame: NSRect(x: 13, y: 106, width: 28, height: 28), fill: Look.tile, radius: 14, name: "Pause or go on")
        pausePicture.contentTintColor = .white
        pause.addSubview(pausePicture)
        pause.toolTip = "Pause"
        pause.onTap = { [weak self] in self?.onPause?() }
        addSubview(stop); addSubview(pause); addSubview(tools)
        tools.pen.onTap = { [weak self] in self?.onPen?() }
        tools.change.onTap = { [weak self] in self?.onSwitch?() }
        tools.adjust.onTap = { [weak self] in self?.onAdjust?() }
    }
    required init?(coder: NSCoder) { nil }
    override func draw(_ dirtyRect: NSRect) {
        Look.dark.setFill()
        NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: 54, height: Self.top), xRadius: 27, yRadius: 27).fill()
    }

    /// Call before each recording.
    func prepare(canSwitch: Bool, mic: Bool) {
        for v in [tools.change!, tools.adjust!] { v.isHidden = !canSwitch }
        tools.changeKeys.isHidden = !canSwitch
        tools.frame.size.height = canSwitch ? 172 : 66
        tools.penKeys.stringValue = "⌃⌘G"
        tools.changeKeys.stringValue = "⌃⌘E"
        tools.needsDisplay = true
        levelTrack.isHidden = !mic; levelBar.isHidden = !mic; noSound.isHidden = true
        time.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        show(seconds: 0, dotOn: false, paused: false)
    }
    func showTools(pen: Bool, flipped: Bool, adjusting: Bool, near: Bool) {
        tools.pen.fill = pen ? NSColor(srgbRed: 1, green: 0x14 / 255, blue: 0x93 / 255, alpha: 1) : Look.tile
        tools.change.fill = flipped ? Look.red : Look.tile
        tools.adjust.fill = adjusting ? Look.red : Look.tile
        tools.alphaValue = near || pen || adjusting ? 1 : 0.4
    }
    func show(seconds: Int, dotOn: Bool, paused: Bool) {
        dot.alphaValue = dotOn && !paused ? 1 : 0.2
        time.alphaValue = paused ? 0.5 : 1
        time.stringValue = seconds >= 3600 ? String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60) : String(format: "%d:%02d", seconds / 60, seconds % 60)
        if seconds == 3600 { time.font = .monospacedDigitSystemFont(ofSize: 10, weight: .semibold) }
        pausePicture.image = NSImage(systemSymbolName: paused ? "play.fill" : "pause.fill", accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: 12, weight: .bold))
    }
    func show(level: Double, silent: Bool, quiet: Bool) {
        let words = quiet && !silent ? "Low voice" : "No sound"
        if noSound.stringValue != words { noSound.stringValue = words }
        let warn = silent || quiet
        noSound.isHidden = !warn
        levelTrack.isHidden = warn; levelBar.isHidden = warn
        levelBar.frame.size.width = 30 * CGFloat(min(1, level * 2.5))
    }
    /// Drag anywhere except the stop button. It then rests on the nearer side.
    override func mouseDown(with event: NSEvent) {
        guard let w = window else { return }
        w.performDrag(with: event)
        guard let s = w.screen ?? NSScreen.main else { return }
        let v = s.visibleFrame
        var f = w.frame
        f.origin.x = f.midX < v.midX ? v.minX + 12 : v.maxX - f.width - 12
        f.origin.y = min(max(f.minY, v.minY + 8), v.maxY - f.height - 8)
        w.setFrame(f, display: true, animate: true)
    }
}

// MARK: - Choosing an area or a window

final class AreaView: FlippedView {
    /// In points from the top left of this screen.
    var rect: CGRect { didSet { needsDisplay = true } }
    var onChange: ((CGRect) -> Void)?
    private enum Grab { case none, new, move, corner(Int) }
    private var grab = Grab.none
    private var startPoint = CGPoint.zero
    private var startRect = CGRect.zero

    init(size: NSSize, rect: CGRect) {
        self.rect = rect
        super.init(frame: NSRect(origin: .zero, size: size))
    }
    required init?(coder: NSCoder) { nil }

    private var corners: [CGPoint] {
        [CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY)]
    }
    override func draw(_ dirtyRect: NSRect) {
        let shade = NSBezierPath(rect: bounds)
        shade.append(NSBezierPath(rect: rect))
        shade.windingRule = .evenOdd
        NSColor(white: 0, alpha: 0.45).setFill(); shade.fill()
        // Almost clear, so a drag inside the area still reaches us.
        NSColor(white: 1, alpha: 0.01).setFill(); NSBezierPath(rect: rect).fill()
        let line = NSBezierPath(rect: rect.insetBy(dx: -1, dy: -1)); line.lineWidth = 2
        NSColor.white.setStroke(); line.stroke()
        for c in corners {
            let d = NSBezierPath(ovalIn: CGRect(x: c.x - 7, y: c.y - 7, width: 14, height: 14))
            NSColor.white.setFill(); d.fill(); Look.red.setStroke(); d.lineWidth = 3; d.stroke()
        }
        let text = "\(Int(rect.width)) × \(Int(rect.height))" as NSString
        let at: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 13, weight: .semibold), .foregroundColor: NSColor.white]
        let size = text.size(withAttributes: at)
        let box = CGRect(x: rect.minX + 12, y: rect.minY + 12, width: size.width + 18, height: size.height + 10)
        Look.dark.setFill(); NSBezierPath(roundedRect: box, xRadius: 7, yRadius: 7).fill()
        text.draw(at: CGPoint(x: box.minX + 9, y: box.minY + 5), withAttributes: at)
    }
    override func mouseDown(with event: NSEvent) {
        startPoint = convert(event.locationInWindow, from: nil); startRect = rect
        if let i = corners.firstIndex(where: { hypot($0.x - startPoint.x, $0.y - startPoint.y) < 18 }) { grab = .corner(i) }
        else if rect.contains(startPoint) { grab = .move }
        else { grab = .new }
    }
    override func mouseDragged(with event: NSEvent) {
        let raw = convert(event.locationInWindow, from: nil)
        let p = CGPoint(x: min(max(raw.x, 0), bounds.width), y: min(max(raw.y, 0), bounds.height))
        func between(_ a: CGPoint, _ b: CGPoint) -> CGRect { CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y)) }
        switch grab {
        case .none: return
        case .new:
            let r = between(startPoint, p)
            if r.width > 8 || r.height > 8 { rect = r.integral }
        case .corner(let i):
            let opposite = [CGPoint(x: startRect.maxX, y: startRect.maxY), CGPoint(x: startRect.minX, y: startRect.maxY), CGPoint(x: startRect.minX, y: startRect.minY), CGPoint(x: startRect.maxX, y: startRect.minY)][i]
            rect = between(opposite, p).integral
        case .move:
            var r = startRect.offsetBy(dx: raw.x - startPoint.x, dy: raw.y - startPoint.y)
            r.origin.x = min(max(r.minX, 0), bounds.width - r.width)
            r.origin.y = min(max(r.minY, 0), bounds.height - r.height)
            rect = r.integral
        }
    }
    override func mouseUp(with event: NSEvent) {
        if rect.width < 80 || rect.height < 60 { rect = startRect }
        grab = .none
        onChange?(rect)
    }
}

final class WindowPickView: FlippedView {
    var onPick: ((Windows.Info) -> Void)?
    var onRecord: (() -> Void)?
    private var recordBox = CGRect.null
    var picked: Windows.Info? { didSet { needsDisplay = true } }
    private var under: Windows.Info? { didSet { if under?.id != oldValue?.id || under?.frame != oldValue?.frame { needsDisplay = true } } }
    private let origin: CGPoint

    /// `origin` is this screen's top left corner, in the Mac's top-left coordinates.
    init(size: NSSize, origin: CGPoint) {
        self.origin = origin
        super.init(frame: NSRect(origin: .zero, size: size))
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil))
    }
    required init?(coder: NSCoder) { nil }
    private func find(at e: NSEvent) -> Windows.Info? {
        let p = convert(e.locationInWindow, from: nil)
        return Windows.top(at: CGPoint(x: p.x + origin.x, y: p.y + origin.y))
    }
    override func mouseMoved(with event: NSEvent) { under = find(at: event) }
    override func mouseExited(with event: NSEvent) { under = nil }
    override func mouseDown(with event: NSEvent) {
        if recordBox.contains(convert(event.locationInWindow, from: nil)) { onRecord?(); return }
        if let w = find(at: event) { onPick?(w) }
    }

    private func label(_ text: String, in r: CGRect) {
        let at: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 16, weight: .semibold), .foregroundColor: NSColor.white]
        let s = text as NSString, size = s.size(withAttributes: at)
        let box = CGRect(x: r.midX - size.width / 2 - 16, y: r.midY - 20, width: size.width + 32, height: 40)
        Look.dark.setFill(); NSBezierPath(roundedRect: box, xRadius: 12, yRadius: 12).fill()
        s.draw(at: CGPoint(x: box.minX + 16, y: box.midY - size.height / 2), withAttributes: at)
    }
    /// The picked window stays bright with a red frame. Everything else is dimmed.
    override func draw(_ dirtyRect: NSRect) {
        func local(_ w: Windows.Info) -> CGRect { w.frame.offsetBy(dx: -origin.x, dy: -origin.y).intersection(bounds) }
        let chosen = picked.map(local)
        let shade = NSBezierPath(rect: bounds)
        if let c = chosen, !c.isNull { shade.append(NSBezierPath(roundedRect: c, xRadius: 10, yRadius: 10)); shade.windingRule = .evenOdd }
        NSColor(white: 0, alpha: 0.5).setFill(); shade.fill()
        if let c = chosen, !c.isNull, let w = picked {
            // Almost clear, so clicks still reach us.
            NSColor(white: 1, alpha: 0.01).setFill(); c.fill()
            let p = NSBezierPath(roundedRect: c.insetBy(dx: 2, dy: 2), xRadius: 10, yRadius: 10); p.lineWidth = 4
            Look.red.setStroke(); p.stroke()
            label(w.app, in: c.offsetBy(dx: 0, dy: -34))
            let box = CGRect(x: c.midX - 76, y: c.midY - 4, width: 152, height: 48)
            Look.red.setFill(); NSBezierPath(roundedRect: box, xRadius: 14, yRadius: 14).fill()
            let at: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 17, weight: .semibold), .foregroundColor: NSColor.white]
            let text = "●  Record" as NSString, size = text.size(withAttributes: at)
            text.draw(at: CGPoint(x: box.midX - size.width / 2, y: box.midY - size.height / 2), withAttributes: at)
            recordBox = box
        } else { recordBox = .null }
        if let u = under, u.id != picked?.id {
            let r = local(u)
            let p = NSBezierPath(roundedRect: r.insetBy(dx: 1.5, dy: 1.5), xRadius: 10, yRadius: 10)
            NSColor(white: 1, alpha: 0.18).setFill(); p.fill()
            NSColor.white.setStroke(); p.lineWidth = 3; p.stroke()
            label("Click to pick \(u.app)", in: r)
        }
    }
}

/// Only with two or more screens: the screen under the pointer stays bright and can be recorded. The others are dimmed.
final class ScreenPickView: FlippedView {
    let screenID: CGDirectDisplayID
    var onRecord: (() -> Void)?
    var onAway: (() -> Void)?
    var lit = false { didSet { if lit != oldValue { needsDisplay = true } } }
    private var button: CGRect { CGRect(x: bounds.midX - 125, y: bounds.midY - 28, width: 250, height: 56) }

    init(size: NSSize, screenID: CGDirectDisplayID) {
        self.screenID = screenID
        super.init(frame: NSRect(origin: .zero, size: size))
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel("Record this screen")
    }
    required init?(coder: NSCoder) { nil }
    override func draw(_ dirtyRect: NSRect) {
        guard lit else { NSColor(white: 0, alpha: 0.55).setFill(); bounds.fill(); return }
        // Almost clear, so clicks still reach us.
        NSColor(white: 1, alpha: 0.01).setFill(); bounds.fill()
        let edge = NSBezierPath(rect: bounds.insetBy(dx: 3, dy: 3)); edge.lineWidth = 6
        Look.red.setStroke(); edge.stroke()
        Look.red.setFill(); NSBezierPath(roundedRect: button, xRadius: 16, yRadius: 16).fill()
        let at: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 18, weight: .semibold), .foregroundColor: NSColor.white]
        let text = "●  Record this screen" as NSString, size = text.size(withAttributes: at)
        text.draw(at: CGPoint(x: button.midX - size.width / 2, y: button.midY - size.height / 2), withAttributes: at)
    }
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) {
        if lit, button.contains(convert(event.locationInWindow, from: nil)) { onRecord?() } else { onAway?() }
    }
    override func accessibilityPerformPress() -> Bool { onRecord?(); return true }
}

/// A thin line around the recorded area. Clicks pass straight through it, and it is never in the video.
final class OutlineView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        let p = NSBezierPath(rect: bounds.insetBy(dx: 1, dy: 1)); p.lineWidth = 2
        Look.red.setStroke(); p.stroke()
    }
}

// MARK: - The small preview after a recording

final class ThumbView: FlippedView, NSDraggingSource {
    var onOpen: (() -> Void)?
    var onDone: (() -> Void)?
    var onDelete: (() -> Void)?
    private(set) var hovering = false
    private let url: URL
    private let image: NSImage
    private var down = CGPoint.zero
    private var dragging = false

    init(url: URL, image: NSImage, size: NSSize) {
        self.url = url; self.image = image
        super.init(frame: NSRect(origin: .zero, size: size))
        setAccessibilityElement(true); setAccessibilityRole(.button); setAccessibilityLabel("Open the saved video")
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil))
    }
    required init?(coder: NSCoder) { nil }
    override func draw(_ dirtyRect: NSRect) {
        let p = NSBezierPath(roundedRect: bounds, xRadius: 10, yRadius: 10)
        NSColor.white.setFill(); p.fill()
        NSBezierPath(roundedRect: bounds.insetBy(dx: 3, dy: 3), xRadius: 8, yRadius: 8).addClip()
        image.draw(in: bounds.insetBy(dx: 3, dy: 3), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    }
    override func mouseEntered(with event: NSEvent) { hovering = true }
    override func mouseExited(with event: NSEvent) { hovering = false }
    override func mouseDown(with event: NSEvent) { down = event.locationInWindow; dragging = false }
    override func mouseDragged(with event: NSEvent) {
        guard !dragging, hypot(event.locationInWindow.x - down.x, event.locationInWindow.y - down.y) > 4 else { return }
        dragging = true
        let item = NSDraggingItem(pasteboardWriter: url as NSURL)
        item.setDraggingFrame(bounds, contents: image)
        beginDraggingSession(with: [item], event: event, source: self)
    }
    override func mouseUp(with event: NSEvent) { if !dragging { onOpen?() } }
    override func menu(for event: NSEvent) -> NSMenu? {
        let m = NSMenu()
        m.addItem(withTitle: "Open", action: #selector(openIt), keyEquivalent: "").target = self
        m.addItem(withTitle: "Show in Finder", action: #selector(findIt), keyEquivalent: "").target = self
        m.addItem(withTitle: "Delete", action: #selector(deleteIt), keyEquivalent: "").target = self
        return m
    }
    @objc private func openIt() { onOpen?() }
    @objc private func findIt() { NSWorkspace.shared.activateFileViewerSelecting([url]) }
    @objc private func deleteIt() { onDelete?() }
    override func accessibilityPerformPress() -> Bool { onOpen?(); return true }
    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { .copy }
    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        dragging = false
        if !operation.isEmpty { onDone?() }
    }
}
