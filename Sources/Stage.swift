import AppKit
import AVFoundation

/// The camera view inside its floating panel: a round or square picture, or the small "Your video" view.
final class CameraView: FlippedView {
    enum Style { case round, box, mini }
    var onMove: ((NSPoint) -> Void)?
    var onResize: ((CGFloat) -> Void)?
    var onDragEnd: (() -> Void)?
    private(set) var dragging = false
    var style = Style.round { didSet { arrange() } }
    var adjustable = false { didSet { arrange() } }
    var splitShare: CGFloat = 0.3 { didSet { arrange() } }
    /// True before recording: the mini view then shows a simple plan instead of the real video.
    var showsPlan = true { didSet { arrange() } }
    /// Where the face is in the camera picture, so this view is framed like the video.
    var face = CGPoint(x: 0.5, y: 0.55)
    var cameraSize = CGSize(width: 16, height: 9)
    /// Returns true while the picture is still sliding.
    @discardableResult
    func follow(_ f: CGPoint, _ size: CGSize) -> Bool {
        guard !holder.isHidden, abs(f.x - face.x) + abs(f.y - face.y) > 0.002 || size != cameraSize else { return false }
        face = f; cameraSize = size
        arrange()
        return true
    }
    /// What can be resized inside the small "Your video" view.
    enum Inside: Equatable {
        case nothing
        case smallScreen(share: CGFloat, left: Bool)
        case cards(share: CGFloat, cameraLeft: Bool)
    }
    var inside = Inside.nothing { didSet { if inside != oldValue { arrange() } } }
    /// The camera picture fills `r` with the face near the middle. This view is a mirror, so left and right are swapped.
    private func framed(in r: CGRect) -> CGRect {
        let k = max(r.width / cameraSize.width, r.height / cameraSize.height)
        let w = cameraSize.width * k, h = cameraSize.height * k
        let x = min(max(r.midX - (1 - face.x) * w, r.maxX - w), r.minX)
        let y = min(max(r.minY + r.height * 0.56 - face.y * h, r.maxY - h), r.minY)
        return CGRect(x: x, y: y, width: w, height: h)
    }

    override var isFlipped: Bool { false }
    private let preview: AVCaptureVideoPreviewLayer
    private let body = CALayer(), plan = CALayer(), video = CALayer(), holder = CALayer(), dashes = CAShapeLayer(), handle = CAShapeLayer()
    private let caption = makeLabel("Your video", .zero, size: 11, weight: .semibold, align: .center)
    private var held: CVPixelBuffer?
    private var resizing = false
    private var last = NSPoint.zero
    static let pad: CGFloat = 12

    init(session: AVCaptureSession) {
        preview = AVCaptureVideoPreviewLayer(session: session)
        super.init(frame: NSRect(x: 0, y: 0, width: 200, height: 200))
        wantsLayer = true
        preview.videoGravity = .resizeAspectFill
        body.backgroundColor = Look.dark.cgColor
        body.masksToBounds = true
        body.borderColor = NSColor.white.cgColor
        body.borderWidth = 3
        plan.backgroundColor = NSColor(white: 0.45, alpha: 1).cgColor
        video.contentsGravity = .resizeAspect
        dashes.fillColor = nil; dashes.strokeColor = Look.red.cgColor; dashes.lineWidth = 2; dashes.lineDashPattern = [6, 4]
        handle.fillColor = NSColor.white.cgColor; handle.strokeColor = Look.red.cgColor; handle.lineWidth = 3
        holder.masksToBounds = true
        holder.addSublayer(preview)
        for l in [plan, holder, video] { body.addSublayer(l) }
        for l in [body, dashes, handle] { layer?.addSublayer(l) }
        caption.wantsLayer = true
        caption.layer?.backgroundColor = Look.dark.cgColor
        caption.layer?.cornerRadius = 5
        addSubview(caption)
    }
    required init?(coder: NSCoder) { nil }

    override func setFrameSize(_ newSize: NSSize) { super.setFrameSize(newSize); arrange() }

    func arrange() {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let r = bounds.insetBy(dx: Self.pad, dy: Self.pad)
        body.frame = r
        body.cornerRadius = style == .round ? r.width / 2 : 12
        let inner = CGRect(origin: .zero, size: r.size)
        let mini = style == .mini
        video.frame = inner; video.isHidden = !mini || showsPlan
        let cards = Painter.cards(in: r.size, share: splitShare, cameraLeft: false)
        let whole = splitShare >= 1
        plan.frame = cards.screen
        plan.cornerRadius = 4
        plan.isHidden = !mini || !showsPlan || whole
        holder.frame = mini && !whole ? cards.camera : inner
        holder.cornerRadius = mini && !whole ? 4 : 0
        holder.isHidden = mini && !showsPlan
        preview.frame = framed(in: CGRect(origin: .zero, size: holder.frame.size))
        body.backgroundColor = mini && !whole ? NSColor(srgbRed: 0.50, green: 0.55, blue: 0.70, alpha: 1).cgColor : Look.dark.cgColor
        caption.isHidden = !mini
        caption.frame = NSRect(x: r.minX + 8, y: r.maxY - 25, width: 72, height: 17)
        dashes.isHidden = !adjustable; handle.isHidden = !adjustable
        let d = r.insetBy(dx: -6, dy: -6), radius = style == .round ? d.width / 2 : 16
        dashes.path = CGPath(roundedRect: d, cornerWidth: radius, cornerHeight: radius, transform: nil)
        // The resize handle sits at the top left, on the edge of the picture.
        let h = style == .round ? CGPoint(x: r.midX - r.width * 0.36, y: r.midY + r.height * 0.36) : CGPoint(x: r.minX, y: r.maxY)
        handle.path = CGPath(ellipseIn: CGRect(x: h.x - 8, y: h.y - 8, width: 16, height: 16), transform: nil)
        if mini { markInside(r) }
        if let c = preview.connection, c.isVideoMirroringSupported {
            c.automaticallyAdjustsVideoMirroring = false
            c.isVideoMirrored = true
        }
        CATransaction.commit()
    }
    /// In the small view, the dashed line and the dot sit on the part that changes size.
    private func markInside(_ r: CGRect) {
        var box = r, dot = CGPoint(x: r.minX, y: r.maxY)
        switch inside {
        case .nothing: break
        case .smallScreen(let share, let left):
            let w = r.width * share, h = w * r.height / max(r.width, 1), gap = r.width * 0.025
            box = CGRect(x: left ? r.minX + gap : r.maxX - gap - w, y: r.minY + gap, width: w, height: h)
            dot = CGPoint(x: left ? box.maxX : box.minX, y: box.maxY)
        case .cards(let share, let cameraLeft):
            let c = Painter.cards(in: r.size, share: share, cameraLeft: cameraLeft).camera
            box = c.offsetBy(dx: r.minX, dy: r.minY)
            dot = CGPoint(x: cameraLeft ? box.maxX : box.minX, y: box.midY)
        }
        dashes.path = CGPath(roundedRect: box, cornerWidth: 4, cornerHeight: 4, transform: nil)
        handle.path = CGPath(ellipseIn: CGRect(x: dot.x - 7, y: dot.y - 7, width: 14, height: 14), transform: nil)
    }
    func show(_ picture: CVPixelBuffer) {
        guard style == .mini, !showsPlan, let s = CVPixelBufferGetIOSurface(picture)?.takeUnretainedValue() else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        video.contents = s
        CATransaction.commit()
        held = picture
    }
    override func mouseDown(with event: NSEvent) {
        guard adjustable else { return }
        let p = convert(event.locationInWindow, from: nil)
        resizing = style == .mini || handle.path?.boundingBox.insetBy(dx: -10, dy: -10).contains(p) == true
        dragging = true
        last = NSEvent.mouseLocation
    }
    override func mouseDragged(with event: NSEvent) {
        guard dragging else { return }
        let p = NSEvent.mouseLocation
        let d = NSPoint(x: p.x - last.x, y: p.y - last.y)
        last = p
        if resizing { onResize?(-d.x) } else { onMove?(d) }
    }
    override func mouseUp(with event: NSEvent) { if dragging { dragging = false; onDragEnd?() } }
}

/// Places the camera on the screen, keeps it out of the pointer's way, and tells the recorder where it is.
@MainActor
final class Stage: NSObject {
    let camera: CameraFeed
    let scene = SceneBox()
    private let panel = FloatPanel(size: NSSize(width: 200, height: 200), level: .statusBar, shadow: false)
    private let view: CameraView
    /// The recorded part of the screen, in the Mac's own coordinates.
    private(set) var region = NSRect.zero
    private var home = NSRect.zero
    private var now = NSRect.zero
    private var dodged = false
    private var away = 0
    private var recording = false
    private var visible = false
    /// True while the Mac's Presenter Overlay shows the person instead of us.
    private var suspended = false
    private var timer: Timer?
    private(set) var adjusting = false
    private(set) var flip = false

    override init() {
        let feed = CameraFeed()
        camera = feed
        view = CameraView(session: feed.session)
        super.init()
        panel.contentView = view
        view.onMove = { [weak self] d in self?.move(d) }
        view.onResize = { [weak self] d in self?.resize(d) }
        view.onDragEnd = { [weak self] in self?.savePlace() }
    }

    private var mini: Bool { Settings.layout == .split || Settings.layout == .camera || flip }
    private let margin: CGFloat = 14

    // MARK: Showing

    /// Before recording: the camera can be moved and resized right away.
    func prepare(region r: NSRect) {
        region = r; recording = false; suspended = false; flip = false; adjusting = true; dodged = false
        refresh(jump: true)
    }
    func startRecording(region r: NSRect) {
        region = r; recording = true; suspended = false; flip = false; adjusting = false; dodged = false
        refresh(jump: true)
    }
    func regionMoved(_ r: NSRect) { region = r; refresh(jump: true) }
    func hide() {
        visible = false; recording = false; adjusting = false
        panel.orderOut(nil)
        timer?.invalidate(); timer = nil
        camera.stop()
    }
    func setAdjusting(_ on: Bool) { adjusting = on; dodged = false; refresh(jump: false) }
    func setFlip(_ on: Bool) {
        flip = on; dodged = false
        // Decide the side once per switch, so the small screen does not jump around.
        if on { let left = camera.face.x > 0.52; scene.change { $0.insetLeft = left } }
        refresh(jump: true)
    }
    func show(_ picture: CVPixelBuffer) { view.show(picture) }
    func suspend(_ on: Bool) { guard recording else { return }; suspended = on; refresh(jump: true) }

    func refresh(jump: Bool) {
        let layout = Settings.layout
        visible = layout.usesCamera && !suspended
        scene.change {
            $0.layout = layout; $0.flip = flip; $0.split = Settings.splitSize; $0.inset = Settings.insetSize
            $0.wantsPreview = recording && mini
        }
        guard visible else { panel.orderOut(nil); timer?.invalidate(); timer = nil; return }
        view.style = mini ? .mini : (layout == .round ? .round : .box)
        view.splitShare = layout == .camera ? 1 : Settings.splitSize
        view.showsPlan = !recording
        markInside()
        view.adjustable = adjusting && layout != .camera
        panel.ignoresMouseEvents = !adjusting
        home = homeFrame()
        if jump { now = home; apply() }
        panel.orderFrontRegardless()
        pace(fast: true)
    }

    private func markInside() {
        if Settings.layout == .split { view.inside = .cards(share: Settings.splitSize, cameraLeft: flip) }
        else if flip { view.inside = .smallScreen(share: Settings.insetSize, left: scene.read().insetLeft) }
        else { view.inside = .nothing }
    }

    /// Smooth while something moves, slow while nothing does. That keeps the Mac cooler.
    private func pace(fast: Bool) {
        let every = fast ? 1.0 / 60 : 1.0 / 15
        if let t = timer, t.timeInterval == every { return }
        timer?.invalidate()
        let t = Timer(timeInterval: every, target: self, selector: #selector(step), userInfo: nil, repeats: true)
        t.tolerance = fast ? 0 : 0.02
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func size() -> NSSize {
        if mini { let w = min(264, region.width * 0.5); return NSSize(width: w, height: (w * region.height / max(region.width, 1)).rounded()) }
        let share = Settings.layout == .round ? Settings.roundSize : Settings.boxSize
        let w = min(max(region.width * share, 90), region.width * 0.5, region.height * 0.8).rounded()
        return NSSize(width: w, height: Settings.layout == .round ? w : (w * 10 / 16).rounded())
    }
    private func homeFrame() -> NSRect {
        let s = size()
        let fx = mini ? 1 : Settings.bubbleX, fy = mini ? 1 : Settings.bubbleY
        let x = region.minX + margin + fx * max(0, region.width - 2 * margin - s.width)
        let top = margin + fy * max(0, region.height - 2 * margin - s.height)
        return NSRect(x: x, y: region.maxY - top - s.height, width: s.width, height: s.height)
    }

    private func apply() {
        panel.setFrame(now.insetBy(dx: -CameraView.pad, dy: -CameraView.pad), display: true)
        if !mini {
            let b = CGRect(x: now.minX - region.minX, y: region.maxY - now.maxY, width: now.width, height: now.height)
            scene.change { $0.bubble = b }
        }
    }

    // MARK: Moving

    /// Many times a second: step aside when the pointer comes, and go back when it leaves.
    @objc private func step() {
        let sliding = view.follow(camera.face, camera.size)
        guard !view.dragging else { return }
        if recording, !adjusting {
            let p = NSEvent.mouseLocation
            if !dodged, home.insetBy(dx: -24, dy: -24).contains(p) { dodged = true; away = 0 }
            else if dodged {
                away = home.insetBy(dx: -50, dy: -50).contains(p) ? 0 : away + 1
                if away > 30 { dodged = false }
            }
        }
        var goal = home
        if dodged {
            goal.origin.x = region.minX + region.maxX - home.maxX
            // A camera in the middle has no other side, so it goes up or down instead.
            if abs(goal.midX - home.midX) < home.width { goal.origin.x = home.minX; goal.origin.y = region.minY + region.maxY - home.maxY }
        }
        let dx = goal.minX - now.minX, dy = goal.minY - now.minY, dw = goal.width - now.width, dh = goal.height - now.height
        guard abs(dx) + abs(dy) + abs(dw) + abs(dh) > 0.01 else { pace(fast: sliding); return }
        pace(fast: true)
        if abs(dx) < 0.6, abs(dy) < 0.6, abs(dw) < 0.6, abs(dh) < 0.6 { now = goal }
        else { now = NSRect(x: now.minX + dx * 0.22, y: now.minY + dy * 0.22, width: now.width + dw * 0.22, height: now.height + dh * 0.22) }
        apply()
    }

    private func move(_ d: NSPoint) {
        guard !mini else { return }
        now.origin.x = min(max(now.minX + d.x, region.minX + margin), region.maxX - margin - now.width)
        now.origin.y = min(max(now.minY + d.y, region.minY + margin), region.maxY - margin - now.height)
        apply()
    }
    private func resize(_ d: CGFloat) {
        if mini {
            let share = d / max(now.width, 1)
            if Settings.layout == .split, !flip || recording {
                Settings.splitSize = min(max(Settings.splitSize + (flip ? -share : share), 0.18), 0.4)
                view.splitShare = Settings.splitSize
            } else {
                // Pulling away from the corner it sits in makes it bigger, on both sides.
                Settings.insetSize = min(max(Settings.insetSize + (scene.read().insetLeft ? -share : share), 0.18), 0.45)
            }
            scene.change { $0.split = Settings.splitSize; $0.inset = Settings.insetSize }
            markInside()
            return
        }
        let share = min(max((now.width + d) / max(region.width, 1), 0.05), 0.5)
        if Settings.layout == .round { Settings.roundSize = share } else { Settings.boxSize = share }
        let s = size()
        // The corner across from the handle stays where it is.
        now = NSRect(x: now.maxX - s.width, y: now.minY, width: s.width, height: s.height)
        now.origin.x = max(now.minX, region.minX + margin)
        now.origin.y = min(now.minY, region.maxY - margin - now.height)
        apply()
    }
    private func savePlace() {
        guard !mini else { return }
        let fw = region.width - 2 * margin - now.width, fh = region.height - 2 * margin - now.height
        Settings.bubbleX = fw > 1 ? min(max((now.minX - region.minX - margin) / fw, 0), 1) : 1
        Settings.bubbleY = fh > 1 ? min(max((region.maxY - now.maxY - margin) / fh, 0), 1) : 1
        home = homeFrame()
    }
}

// MARK: - Neon pen

/// A clear sheet over the screen. The recorder is told to keep it in the video, so viewers see the lines.
final class PenView: FlippedView {
    override var isFlipped: Bool { false }
    private var line: CGMutablePath?
    private var group: CALayer?
    /// Finished lines that still wait to fade. They go together, so a whole word stays until it is done.
    private var waiting: [CALayer] = []
    private var fadeRound = 0
    private var lastPoint = CGPoint.zero
    private var timer: Timer?
    private let nib = CAShapeLayer()
    private static let pink = NSColor(srgbRed: 1, green: 0x14 / 255, blue: 0x93 / 255, alpha: 1).cgColor
    var onScroll: (() -> Void)?
    var active = false {
        didSet {
            guard active != oldValue else { return }
            nib.isHidden = !active
            timer?.invalidate(); timer = nil
            if active {
                follow()
                // The dot follows the pointer everywhere, also over our own buttons.
                let t = Timer(timeInterval: 1.0 / 60, target: self, selector: #selector(follow), userInfo: nil, repeats: true)
                RunLoop.main.add(t, forMode: .common)
                timer = t
            } else { finish() }
        }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        nib.path = CGPath(ellipseIn: CGRect(x: -7, y: -7, width: 14, height: 14), transform: nil)
        nib.fillColor = NSColor.white.cgColor; nib.strokeColor = Self.pink; nib.lineWidth = 3
        nib.shadowColor = Self.pink; nib.shadowRadius = 8; nib.shadowOpacity = 1; nib.shadowOffset = .zero
        nib.isHidden = true
        layer?.addSublayer(nib)
    }
    required init?(coder: NSCoder) { nil }

    @objc private func follow() {
        guard let w = window else { return }
        let p = convert(w.convertPoint(fromScreen: NSEvent.mouseLocation), from: nil)
        guard p != nib.position else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true); nib.position = p; CATransaction.commit()
    }
    private func stroke(_ color: CGColor, _ width: CGFloat) -> CAShapeLayer {
        let s = CAShapeLayer()
        s.fillColor = nil; s.strokeColor = color; s.lineWidth = width; s.lineCap = .round; s.lineJoin = .round
        s.actions = ["path": NSNull()]
        return s
    }
    override func mouseDown(with event: NSEvent) {
        guard active else { return }
        finish()
        fadeRound += 1
        let p = convert(event.locationInWindow, from: nil)
        let m = CGMutablePath(); m.move(to: p); m.addLine(to: CGPoint(x: p.x + 0.1, y: p.y))
        let g = CALayer(), glow = stroke(Self.pink, 8), core = stroke(CGColor(red: 1, green: 0.92, blue: 0.97, alpha: 1), 2.5)
        glow.shadowColor = Self.pink; glow.shadowRadius = 10; glow.shadowOpacity = 1; glow.shadowOffset = .zero
        g.addSublayer(glow); g.addSublayer(core)
        layer?.insertSublayer(g, below: nib)
        line = m; group = g; lastPoint = p
        redraw(); follow()
    }
    override func mouseDragged(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        follow()
        guard let m = line, hypot(p.x - lastPoint.x, p.y - lastPoint.y) > 2 else { return }
        // Curves through the middle of each step, so quick drawing still looks smooth.
        m.addQuadCurve(to: CGPoint(x: (lastPoint.x + p.x) / 2, y: (lastPoint.y + p.y) / 2), control: lastPoint)
        lastPoint = p
        redraw()
    }
    override func mouseUp(with event: NSEvent) { finish() }
    private func redraw() {
        guard let m = line?.copy() else { return }
        group?.sublayers?.forEach { ($0 as? CAShapeLayer)?.path = m }
    }
    /// The fade starts 2 seconds after the last line. A new line starts the wait again.
    private func finish() {
        guard let g = group else { return }
        line = nil; group = nil
        waiting.append(g)
        fadeRound += 1
        let round = fadeRound
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self, self.fadeRound == round else { return }
            self.fadeAll()
        }
    }
    private func fadeAll() {
        let old = waiting
        waiting = []
        for g in old {
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 1; fade.toValue = 0
            fade.duration = 0.8
            fade.fillMode = .forwards
            fade.isRemovedOnCompletion = false
            g.add(fade, forKey: "fade")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) { old.forEach { $0.removeFromSuperlayer() } }
    }
    func clear() {
        line = nil; group = nil; waiting = []
        fadeRound += 1
        layer?.sublayers?.filter { $0 !== nib }.forEach { $0.removeFromSuperlayer() }
    }
    override func scrollWheel(with event: NSEvent) { onScroll?() }
}
