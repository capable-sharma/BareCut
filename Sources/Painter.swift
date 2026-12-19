import AppKit
import AVFoundation
import CoreImage
import Metal
import Vision

/// How the video looks right now. The bubble is in points from the top left of the recorded area.
struct Scene {
    var layout = Layout.round
    var flip = false
    var bubble = CGRect.zero
    var split: CGFloat = 0.3
    var inset: CGFloat = 0.28
    /// The small screen goes to the side where the person's face is not.
    var insetLeft = false
    var wantsPreview = false
    var version = 0
    var usesCamera: Bool { layout.usesCamera }
}

/// The buttons change the scene on the main thread while the recorder reads it on its own.
final class SceneBox: @unchecked Sendable {
    private let lock = NSLock()
    private var scene = Scene()
    func read() -> Scene { lock.lock(); defer { lock.unlock() }; return scene }
    func change(_ edit: (inout Scene) -> Void) { lock.lock(); edit(&scene); scene.version += 1; lock.unlock() }
}

/// The camera. It only runs while a layout needs it.
final class CameraFeed: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "app.barecut.camera", qos: .userInitiated)
    private let lock = NSLock()
    private let output = AVCaptureVideoDataOutput()
    private var picture: CVPixelBuffer?
    private var pictures = 0
    private var wanted = false
    private var deviceID: String?
    private let faceQueue = DispatchQueue(label: "app.barecut.face", qos: .utility)
    private var faceBusy = false
    /// Look for the face often while the person moves, and rarely while they sit still.
    private var faceEvery = 10, sinceFace = 10
    private var faceGoal = CGPoint(x: 0.5, y: 0.55)
    private var faceNow = CGPoint(x: 0.5, y: 0.55)
    private var pictureSize = CGSize(width: 16, height: 9)

    override init() {
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(lost(_:)), name: AVCaptureDevice.wasDisconnectedNotification, object: nil)
    }
    var latest: CVPixelBuffer? { lock.lock(); defer { lock.unlock() }; return picture }
    var count: Int { lock.lock(); defer { lock.unlock() }; return pictures }
    /// Where the face is, from 0 to 1, from the bottom left. It moves slowly, so the picture never jumps.
    var face: CGPoint { lock.lock(); defer { lock.unlock() }; return faceNow }
    var size: CGSize { lock.lock(); defer { lock.unlock() }; return pictureSize }
    var isRunning: Bool { lock.lock(); defer { lock.unlock() }; return wanted }

    func start(_ device: AVCaptureDevice) {
        lock.lock(); wanted = true; lock.unlock()
        queue.async {
            if self.deviceID != device.uniqueID {
                self.session.beginConfiguration()
                self.session.inputs.forEach { self.session.removeInput($0) }
                self.session.sessionPreset = .high
                do {
                    let input = try AVCaptureDeviceInput(device: device)
                    if self.session.canAddInput(input) { self.session.addInput(input); self.deviceID = device.uniqueID }
                } catch { Log.write("camera: \(error.localizedDescription)") }
                if self.session.outputs.isEmpty {
                    // The camera's own format. Asking for another one makes the Mac convert every picture.
                    self.output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange]
                    self.output.alwaysDiscardsLateVideoFrames = true
                    self.output.setSampleBufferDelegate(self, queue: self.queue)
                    if self.session.canAddOutput(self.output) { self.session.addOutput(self.output) }
                }
                self.session.commitConfiguration()
            }
            if !self.session.isRunning { self.session.startRunning(); Log.write("camera on: \(device.localizedName)") }
        }
    }
    func stop() {
        lock.lock(); wanted = false; lock.unlock()
        queue.async {
            // A new start may have come in the meantime.
            guard !self.isRunning, self.session.isRunning else { return }
            self.session.stopRunning()
            self.clear()
            Log.write("camera off")
        }
    }
    private func clear() { lock.lock(); picture = nil; pictures = 0; lock.unlock() }
    @objc private func lost(_ n: Notification) {
        guard let d = n.object as? AVCaptureDevice, d.uniqueID == deviceID else { return }
        Log.write("camera unplugged")
        queue.async { self.deviceID = nil; self.clear() }
    }
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let p = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        lock.lock()
        picture = p; pictures += 1
        pictureSize = CGSize(width: CVPixelBufferGetWidth(p), height: CVPixelBufferGetHeight(p))
        faceNow.x += (faceGoal.x - faceNow.x) * 0.07
        faceNow.y += (faceGoal.y - faceNow.y) * 0.07
        sinceFace += 1
        let look = sinceFace >= faceEvery && !faceBusy
        if look { faceBusy = true; sinceFace = 0 }
        lock.unlock()
        if look { faceQueue.async { Work.measure("face") { self.findFace(in: p) } } }
    }
    /// See where the face is. This stays on the Mac and is not saved.
    private func findFace(in p: CVPixelBuffer) {
        let ask = VNDetectFaceRectanglesRequest()
        try? VNImageRequestHandler(cvPixelBuffer: p, options: [:]).perform([ask])
        let box = ask.results?.map { $0.boundingBox }.max { $0.width < $1.width }
        lock.lock()
        faceBusy = false
        // Small movements are ignored, so the frame stays calm while the person talks.
        if let b = box, b.width > 0.06, hypot(b.midX - faceGoal.x, b.midY - faceGoal.y) > 0.05 {
            faceGoal = CGPoint(x: b.midX, y: b.midY); faceEvery = 10
        } else { faceEvery = min(faceEvery + 10, 40) }
        lock.unlock()
    }
}

/// Puts the screen and the camera together into one picture, on the graphics chip.
final class Painter {
    private let width: CGFloat, height: CGFloat, perPoint: CGFloat
    private let context: CIContext
    private let background: CIImage
    private let softBackground: CIImage
    private var shownFlip: Bool?
    private var moveStart = 0.0
    private let moveLength = 0.35

    init(width: Int, height: Int, pixelsPerPoint: CGFloat) {
        self.width = CGFloat(width); self.height = CGFloat(height); perPoint = pixelsPerPoint
        let options: [CIContextOption: Any] = [.workingColorSpace: NSNull(), .outputColorSpace: NSNull(), .cacheIntermediates: false]
        if let gpu = MTLCreateSystemDefaultDevice() { context = CIContext(mtlDevice: gpu, options: options) } else { context = CIContext(options: options) }
        let all = CGRect(x: 0, y: 0, width: width, height: height)
        let dark = CIImage(color: CIColor(red: 0.043, green: 0.051, blue: 0.055)).cropped(to: all)
        background = dark
        let fade = CIFilter(name: "CILinearGradient", parameters: [
            "inputPoint0": CIVector(x: 0, y: CGFloat(height)), "inputPoint1": CIVector(x: CGFloat(width), y: 0),
            "inputColor0": CIColor(red: 0.62, green: 0.66, blue: 0.80), "inputColor1": CIColor(red: 0.38, green: 0.43, blue: 0.60)
        ])?.outputImage
        softBackground = (fade ?? dark).cropped(to: all)
    }

    var isMoving: Bool { CFAbsoluteTimeGetCurrent() - moveStart < moveLength + 0.1 }

    private struct Place {
        var screen: CGRect, screenRadius: CGFloat, screenAlpha: CGFloat
        var camera: CGRect, cameraRadius: CGFloat, cameraAlpha: CGFloat
        var cameraOnTop: Bool
        /// 1 when the camera fills the video and the screen is small, 0 otherwise, and in between while switching.
        var big: CGFloat = 0
    }

    /// Where both pictures go, in pixels from the top left.
    private func place(_ s: Scene, flip: Bool) -> Place {
        let full = CGRect(x: 0, y: 0, width: width, height: height)
        switch s.layout {
        case .single:
            return Place(screen: full, screenRadius: 0, screenAlpha: 1, camera: full, cameraRadius: 0, cameraAlpha: 0, cameraOnTop: true)
        case .camera:
            return Place(screen: full, screenRadius: 0, screenAlpha: 0, camera: full, cameraRadius: 0, cameraAlpha: 1, cameraOnTop: true)
        case .split:
            let c = Self.cards(in: CGSize(width: width, height: height), share: s.split, cameraLeft: flip)
            return Place(screen: c.screen, screenRadius: 12 * perPoint, screenAlpha: 1, camera: c.camera, cameraRadius: 12 * perPoint, cameraAlpha: 1, cameraOnTop: true)
        case .round, .box:
            if flip {
                let w = width * s.inset, h = w * height / width, gap = width * 0.025
                return Place(screen: CGRect(x: s.insetLeft ? gap : width - w - gap, y: height - h - gap, width: w, height: h).integral, screenRadius: 10 * perPoint, screenAlpha: 1,
                             camera: full, cameraRadius: 0, cameraAlpha: 1, cameraOnTop: false, big: 1)
            }
            let b = s.bubble
            let c = CGRect(x: b.minX * perPoint, y: b.minY * perPoint, width: b.width * perPoint, height: b.height * perPoint)
            return Place(screen: full, screenRadius: 0, screenAlpha: 1, camera: c, cameraRadius: s.layout == .round ? c.width / 2 : 14 * perPoint, cameraAlpha: 1, cameraOnTop: true)
        }
    }

    private func current(_ s: Scene) -> Place {
        let now = CFAbsoluteTimeGetCurrent()
        if shownFlip == nil { shownFlip = s.flip }
        if shownFlip != s.flip { shownFlip = s.flip; moveStart = now }
        let goal = place(s, flip: s.flip)
        let t = (now - moveStart) / moveLength
        guard t < 1 else { return goal }
        let from = place(s, flip: !s.flip)
        let p = CGFloat(1 - pow(1 - max(0, t), 3))
        func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * p }
        func mix(_ a: CGRect, _ b: CGRect) -> CGRect { CGRect(x: mix(a.minX, b.minX), y: mix(a.minY, b.minY), width: mix(a.width, b.width), height: mix(a.height, b.height)) }
        var out = goal
        out.screen = mix(from.screen, goal.screen)
        out.screenRadius = mix(from.screenRadius, goal.screenRadius)
        out.screenAlpha = mix(from.screenAlpha, goal.screenAlpha)
        out.big = mix(from.big, goal.big)
        out.cameraAlpha = mix(from.cameraAlpha, goal.cameraAlpha)
        if s.layout == .split { out.camera = mix(from.camera, goal.camera) }
        else if s.layout.canSwitch { out.camera = CGRect(x: 0, y: 0, width: width, height: height); out.cameraRadius = 0; out.cameraOnTop = false }
        return out
    }

    /// Side by side: two cards of the same height, with an even border around them.
    static func cards(in size: CGSize, share: CGFloat, cameraLeft: Bool) -> (screen: CGRect, camera: CGRect) {
        let edge = size.width * 0.02, gap = size.width * 0.012
        let room = size.width - 2 * edge - gap
        let cw = room * share, sw = room - cw
        let h = sw * size.height / size.width, y = (size.height - h) / 2
        return (CGRect(x: cameraLeft ? edge + cw + gap : edge, y: y, width: sw, height: h).integral,
                CGRect(x: cameraLeft ? edge : edge + sw + gap, y: y, width: cw, height: h).integral)
    }

    private func rounded(_ r: CGRect, _ radius: CGFloat) -> CIImage? {
        guard let f = CIFilter(name: "CIRoundedRectangleGenerator") else { return nil }
        f.setValue(CIVector(cgRect: r), forKey: "inputExtent")
        f.setValue(min(radius, r.width / 2, r.height / 2), forKey: "inputRadius")
        f.setValue(CIColor(red: 1, green: 1, blue: 1), forKey: "inputColor")
        return f.outputImage
    }

    private func put(_ image: CIImage, in top: CGRect, radius: CGFloat, alpha: CGFloat, rim: Bool = true, face: CGPoint? = nil, aim: CGPoint = CGPoint(x: 0.5, y: 0.56), zoom: CGFloat = 1, over base: CIImage) -> CIImage {
        guard alpha > 0.01, top.width > 2, top.height > 2 else { return base }
        let r = CGRect(x: top.minX, y: height - top.maxY, width: top.width, height: top.height)
        let e = image.extent
        var scale = max(r.width / e.width, r.height / e.height) * zoom
        var i = image, under = base
        if abs(scale - 1) > 0.0005 || e.size != r.size {
            if scale < 0.85 {
                // A hair bigger, so the soft edge of the shrunk picture is cropped away.
                scale *= 1.004
                i = i.applyingFilter("CILanczosScaleTransform", parameters: [kCIInputScaleKey: scale, kCIInputAspectRatioKey: 1.0])
            } else { i = i.clampedToExtent().transformed(by: CGAffineTransform(scaleX: scale, y: scale)) }
        }
        var x = r.midX - e.midX * scale, y = r.midY - e.midY * scale
        if let face {
            // Slide the picture so the face comes to `aim`, but never so far that an edge shows.
            x = min(max(r.minX + r.width * aim.x - (e.minX + e.width * face.x) * scale, r.maxX - e.maxX * scale), r.minX - e.minX * scale)
            y = min(max(r.minY + r.height * aim.y - (e.minY + e.height * face.y) * scale, r.maxY - e.maxY * scale), r.minY - e.minY * scale)
        }
        i = i.transformed(by: CGAffineTransform(translationX: x, y: y)).cropped(to: r)
        if radius > 0.5, let shape = rounded(r, radius) {
            i = i.applyingFilter("CISourceInCompositing", parameters: [kCIInputBackgroundImageKey: shape])
            let edge = 2.5 * perPoint
            if rim, let rim = rounded(r.insetBy(dx: -edge, dy: -edge), radius + edge) { under = rim.composited(over: under) }
        }
        if alpha < 0.99 { i = i.applyingFilter("CIColorMatrix", parameters: ["inputAVector": CIVector(x: 0, y: 0, z: 0, w: alpha)]) }
        return i.composited(over: under)
    }

    func paint(screen: CVPixelBuffer, camera: CVPixelBuffer?, face: CGPoint, look: Scene, into out: CVPixelBuffer) {
        var s = look
        // Without a camera picture, show the screen alone rather than a black hole.
        // In "Camera only" the screen must never appear by surprise, so the picture stays dark.
        if camera == nil, s.layout != .camera { s.layout = .single; s.flip = false }
        let p = current(s)
        let a = CIImage(cvPixelBuffer: screen)
        let cards = s.layout == .split
        var picture = cards ? softBackground : background
        // With the camera big, zoom in a little and move the person away from the small screen.
        let aside = s.inset / 2 * p.big
        let aim = CGPoint(x: s.insetLeft ? 0.5 + aside : 0.5 - aside, y: 0.56)
        func drawScreen() { picture = put(a, in: p.screen, radius: p.screenRadius, alpha: p.screenAlpha, rim: !cards, over: picture) }
        func drawCamera() {
            if let camera { picture = put(CIImage(cvPixelBuffer: camera), in: p.camera, radius: p.cameraRadius, alpha: p.cameraAlpha, rim: !cards, face: face, aim: aim, zoom: 1 + 0.15 * p.big, over: picture) }
        }
        if p.cameraOnTop { drawScreen(); drawCamera() } else { drawCamera(); drawScreen() }
        CVBufferPropagateAttachments(screen, out)
        context.render(picture, to: out, bounds: CGRect(x: 0, y: 0, width: width, height: height), colorSpace: nil)
    }
}
