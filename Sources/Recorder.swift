import AppKit
import AVFoundation
import ScreenCaptureKit

/// What to record. Areas are in points from the top left of their screen.
enum Target {
    case screen(CGDirectDisplayID)
    case area(CGDirectDisplayID, CGRect)
    case window(CGWindowID)
}

/// Takes pictures from macOS, adds the microphone, and writes one video file.
/// Everything that touches the file happens on `queue`.
final class Recorder: NSObject, SCStreamOutput, SCStreamDelegate, AVCaptureAudioDataOutputSampleBufferDelegate, @unchecked Sendable {
    /// Called on the main thread when macOS stops the recording by itself.
    var onInterrupted: ((String?) -> Void)?
    /// Called on the main thread when the Mac's own Presenter Overlay starts or stops.
    var onOverlay: ((Bool) -> Void)?
    private var overlay = false
    /// Set on the main thread as soon as a stop begins. After that, the stream is left alone.
    private var closing = false
    private var streamGone = false
    /// True when macOS has already ended the capture.
    var isGone: Bool { streamGone }
    /// The capture runs, but nothing is written yet. This keeps a question from macOS out of the video.
    private var held = true
    private(set) var target: Target
    private let workingURL: URL
    private let micDevice: AVCaptureDevice?
    private let camera: CameraFeed
    private let scene: SceneBox
    private let penWindowID: CGWindowID
    /// Called on the main thread with the finished picture, for the small "Your video" view.
    var onPreview: ((CVPixelBuffer) -> Void)?
    /// Called on the main thread when a recorded window moves. Points from the top left of the main screen.
    var onRegion: ((CGRect) -> Void)?
    private let queue = DispatchQueue(label: "app.barecut.record", qos: .userInitiated)
    private let hostClock = CMClockGetHostTimeClock()

    private var stream: SCStream?
    private var config = SCStreamConfiguration()
    private var displayID: CGDirectDisplayID = 0
    private var session: AVCaptureSession?
    /// Only there when the person wants the Mac's own sound in the video too.
    private let mixer: Mixer? = Settings.macSound ? Mixer() : nil
    private var macGain: Float = 0.9
    private var macPieces = 0
    private var macPeak: Float = 0
    private var macFormatLogged = false
    private var soundFormat: CMAudioFormatDescription?

    private var writer: AVAssetWriter?
    private var videoInput: AVAssetWriterInput?
    private var audioInput: AVAssetWriterInput?
    private var adaptor: AVAssetWriterInputPixelBufferAdaptor?
    private var painter: Painter?
    private var clockwork: DispatchSourceTimer?
    private var screenPicture: CVPixelBuffer?
    private var screenIsNew = false
    private var lastCameraCount = 0
    private var lastSceneVersion = -1
    private var ticks = 0
    private var slowest = 0.0
    private var frozen = false
    private var frozenAt = CMTime.invalid
    private var paused = false
    private var pausedAt = CMTime.zero
    private var resumedAt = CMTime.zero
    private var leftOut = CMTime.zero
    private var voice = 0.0, lastGain = 1.0, floorLevel = 0.003
    private var talkLeft = 0
    /// For turning the Mac's sound down: how long speech has gone on, and how long to stay down after it.
    private var talkRun = 0, duckLeft = 0
    private var lastIn = 0.0, lastOut = 0.0
    private let levelLock = NSLock()
    private var level = 0.0
    private var lastMade: CVPixelBuffer?
    private var startTime = CMTime.invalid
    private var lastTime = CMTime.invalid
    private var started = false
    private var stopping = false
    private var failed = false
    private var frames = 0, dropped = 0, soundBuffers = 0, soundPeak = 0

    init(target: Target, mic: AVCaptureDevice?, camera: CameraFeed, scene: SceneBox, penWindowID: CGWindowID) {
        self.target = target
        micDevice = mic
        self.camera = camera; self.scene = scene; self.penWindowID = penWindowID
        workingURL = Places.working.appendingPathComponent(UUID().uuidString + ".mov")
        super.init()
    }

    // MARK: Start

    func start() async throws {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        let me = content.applications.first { $0.processID == getpid() }
        Log.write("start: found own app to leave out = \(me != nil), pen window = \(content.windows.contains { $0.windowID == penWindowID })")

        let rect: CGRect
        var includeApp: SCRunningApplication?
        switch target {
        case .screen(let id):
            displayID = id
            rect = CGRect(origin: .zero, size: CGDisplayBounds(id).size)
        case .area(let id, let r):
            displayID = id
            rect = r.intersection(CGRect(origin: .zero, size: CGDisplayBounds(id).size))
        case .window(let id):
            guard let w = Windows.info(id), let a = content.applications.first(where: { $0.processID == w.pid }) else {
                throw AppError("That window is not open any more. Pick it again.")
            }
            let mid = CGPoint(x: w.frame.midX, y: w.frame.midY)
            displayID = content.displays.first { CGDisplayBounds($0.displayID).contains(mid) }?.displayID ?? CGMainDisplayID()
            includeApp = a
            rect = localRect(for: w.frame)
        }
        guard let display = content.displays.first(where: { $0.displayID == displayID }) else {
            throw AppError("That screen is not connected any more.")
        }
        guard rect.width >= 40, rect.height >= 40 else { throw AppError("The area is too small to record.") }

        // Our own buttons are left out of the video here. Only the pen's drawing is let back in.
        let pen = content.windows.filter { $0.windowID == penWindowID }
        let filter: SCContentFilter
        if let a = includeApp {
            filter = SCContentFilter(display: display, including: [a], exceptingWindows: pen)
        } else {
            filter = SCContentFilter(display: display, excludingApplications: me.map { [$0] } ?? [], exceptingWindows: pen)
        }

        let scale = CGFloat(filter.pointPixelScale)
        var w = rect.width * scale, h = rect.height * scale
        let shrink = min(1, Settings.videoSize.longestSide / max(w, h), 2304 / h)
        w *= shrink; h *= shrink
        let width = max(2, Int(w / 2) * 2), height = max(2, Int(h / 2) * 2)

        config.width = width
        config.height = height
        config.sourceRect = rect
        config.scalesToFit = true
        config.showsCursor = true
        config.minimumFrameInterval = CMTime(value: 1, timescale: 30)
        config.queueDepth = 6
        config.pixelFormat = kCVPixelFormatType_32BGRA
        config.colorSpaceName = CGColorSpace.sRGB
        if mixer != nil {
            config.capturesAudio = true
            config.excludesCurrentProcessAudio = true
            config.sampleRate = Mixer.rate
            config.channelCount = 2
        }

        try makeWriter(width: width, height: height)
        painter = Painter(width: width, height: height, pixelsPerPoint: CGFloat(width) / rect.width)
        if let mic = micDevice { try startMic(mic) }

        let s = SCStream(filter: filter, configuration: config, delegate: self)
        try s.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
        if mixer != nil { try s.addStreamOutput(self, type: .audio, sampleHandlerQueue: queue) }
        stream = s
        do { try await s.startCapture() } catch { session?.stopRunning(); writer?.cancelWriting(); throw error }
        startClockwork()
        Log.write("capturing \(width)x\(height), rect \(rect), mic = \(micDevice?.localizedName ?? "off"), system sound = \(mixer != nil)")
    }

    private func makeWriter(width: Int, height: Int) throws {
        let wr = try AVAssetWriter(outputURL: workingURL, fileType: .mov)
        // Saves a usable piece every 2 seconds, so a crash cannot lose the video.
        wr.movieFragmentInterval = CMTime(value: 2, timescale: 1)
        let bitrate = min(24_000_000, max(1_500_000, Int(Double(width * height) * 30 * Settings.videoSize.bitsPerPixel)))
        let v = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoColorPropertiesKey: [
                AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2
            ],
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: bitrate,
                AVVideoExpectedSourceFrameRateKey: 30,
                AVVideoMaxKeyFrameIntervalDurationKey: 2,
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel
            ] as [String: Any]
        ])
        v.expectsMediaDataInRealTime = true
        guard wr.canAdd(v) else { throw AppError("This Mac could not prepare the video.") }
        wr.add(v)
        adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: v, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height,
            kCVPixelBufferMetalCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any]()
        ])
        if micDevice != nil || mixer != nil {
            let a = AVAssetWriterInput(mediaType: .audio, outputSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 48_000, AVNumberOfChannelsKey: mixer == nil ? 1 : 2, AVEncoderBitRateKey: mixer == nil ? 128_000 : 192_000
            ])
            a.expectsMediaDataInRealTime = true
            if wr.canAdd(a) { wr.add(a); audioInput = a }
        }
        guard wr.startWriting() else { throw wr.error ?? AppError("The video file could not be created.") }
        writer = wr; videoInput = v
    }

    private func startMic(_ mic: AVCaptureDevice) throws {
        let s = AVCaptureSession()
        let input = try AVCaptureDeviceInput(device: mic)
        let output = AVCaptureAudioDataOutput()
        output.audioSettings = [
            AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 48_000, AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false
        ]
        output.setSampleBufferDelegate(self, queue: queue)
        guard s.canAddInput(input), s.canAddOutput(output) else { throw AppError("The microphone could not be used.") }
        s.addInput(input); s.addOutput(output)
        s.startRunning()
        session = s
    }

    /// 30 times a second: if anything changed, paint one finished picture and write it.
    private func startClockwork() {
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now(), repeating: 1.0 / 30, leeway: .milliseconds(2))
        t.setEventHandler { [weak self] in Work.measure("pictures") { self?.beat() } }
        t.resume()
        clockwork = t
    }

    /// While Presenter Overlay is on, macOS puts the person into the screen picture itself. Ours steps back.
    private func currentLook() -> Scene {
        var s = scene.read()
        if overlay { s.layout = .single; s.flip = false }
        return s
    }
    func outputVideoEffectDidStart(for stream: SCStream) {
        Log.write("Presenter Overlay on")
        queue.async { self.overlay = true }
        DispatchQueue.main.async { self.onOverlay?(true) }
    }
    func outputVideoEffectDidStop(for stream: SCStream) {
        Log.write("Presenter Overlay off")
        // The camera needs a moment before it sends real pictures again.
        queue.asyncAfter(deadline: .now() + 0.6) { self.overlay = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { self.onOverlay?(false) }
    }

    private func beat() {
        guard !stopping, !held, !frozen, !paused, !failed, screenPicture != nil else { return }
        ticks += 1
        writeMixedSound(upTo: CMTimeSubtract(CMTimeSubtract(CMClockGetTime(hostClock), leftOut), CMTime(value: 1, timescale: 4)), atLeast: 1_024)
        let now = CMTimeSubtract(CMClockGetTime(hostClock), leftOut)
        let look = currentLook()
        // Give the camera a moment, so the first picture already shows the person.
        if !started, look.usesCamera, camera.isRunning, camera.count == 0, ticks < 60 { return }
        let cameraIsNew = look.usesCamera && camera.count != lastCameraCount
        let changed = screenIsNew || cameraIsNew || look.version != lastSceneVersion || (painter?.isMoving ?? false)
        // When nothing moves, repeat the picture now and then, so the video keeps its length.
        let quiet = started ? CMTimeGetSeconds(CMTimeSubtract(now, lastTime)) : 1
        guard changed || quiet > 0.5 else { return }
        screenIsNew = false; lastCameraCount = camera.count; lastSceneVersion = look.version
        paint(at: now, look)
    }

    // MARK: Pictures and sound

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        if type == .audio { Work.measure("sound") { takeMacSound(sampleBuffer) }; return }
        guard type == .screen, !stopping, CMSampleBufferIsValid(sampleBuffer),
              let list = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
              let raw = list.first?[.status] as? Int, SCFrameStatus(rawValue: raw) == .complete,
              let picture = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        screenPicture = picture
        screenIsNew = true
    }

    private func paint(at time: CMTime, _ look: Scene) {
        guard !failed, let writer, let input = videoInput, let adaptor, let painter, let screen = screenPicture else { return }
        if started, CMTimeCompare(time, lastTime) <= 0 { return }
        guard input.isReadyForMoreMediaData, let pool = adaptor.pixelBufferPool else { dropped += 1; return }
        var made: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made)
        guard let picture = made else { dropped += 1; return }
        let t0 = CFAbsoluteTimeGetCurrent()
        painter.paint(screen: screen, camera: look.usesCamera ? camera.latest : nil, face: camera.face, look: look, into: picture)
        slowest = max(slowest, CFAbsoluteTimeGetCurrent() - t0)
        if !started {
            writer.startSession(atSourceTime: time)
            startTime = time; started = true
        }
        if adaptor.append(picture, withPresentationTime: time) {
            lastTime = time; frames += 1; lastMade = picture
            if look.wantsPreview, frames % 2 == 0 { DispatchQueue.main.async { self.onPreview?(picture) } }
        } else {
            failed = true
            let why = writer.error?.localizedDescription ?? "unknown"
            Log.write("writer failed: \(why)")
            DispatchQueue.main.async { self.onInterrupted?("The video could not be written: \(why)") }
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        Work.measure("sound") { takeVoice(sampleBuffer) }
    }

    private func takeVoice(_ sampleBuffer: CMSampleBuffer) {
        guard started, !stopping, !paused, !failed, let input = audioInput, let session else { return }
        var info = CMSampleTimingInfo()
        guard CMSampleBufferGetSampleTimingInfo(sampleBuffer, at: 0, timingInfoOut: &info) == noErr else { return }
        // The microphone has its own clock. Move its times onto the screen's clock, so both stay in step.
        if let clock = session.synchronizationClock {
            info.presentationTimeStamp = CMSyncConvertTime(info.presentationTimeStamp, from: clock, to: hostClock)
        }
        guard CMTimeCompare(info.presentationTimeStamp, resumedAt) >= 0 else { return }
        info.presentationTimeStamp = CMTimeSubtract(info.presentationTimeStamp, leftOut)
        info.decodeTimeStamp = .invalid
        liftVoice(sampleBuffer)
        if let mixer {
            let voice = Self.numbers(sampleBuffer)
            mixer.add(.mic, voice, voice, at: place(info.presentationTimeStamp))
            soundBuffers += 1
            return
        }
        guard CMTimeCompare(info.presentationTimeStamp, startTime) >= 0, input.isReadyForMoreMediaData else { return }
        var copy: CMSampleBuffer?
        CMSampleBufferCreateCopyWithNewTiming(allocator: nil, sampleBuffer: sampleBuffer, sampleTimingEntryCount: 1, sampleTimingArray: &info, sampleBufferOut: &copy)
        if let copy, input.append(copy) { soundBuffers += 1 }
    }

    // MARK: The Mac's own sound

    /// How many samples after the start of the video this moment is.
    private func place(_ t: CMTime) -> Int { Int((CMTimeGetSeconds(CMTimeSubtract(t, startTime)) * Double(Mixer.rate)).rounded()) }

    private static func numbers(_ b: CMSampleBuffer) -> [Float] {
        guard let block = CMSampleBufferGetDataBuffer(b) else { return [] }
        let bytes = CMBlockBufferGetDataLength(block)
        var raw = [Int16](repeating: 0, count: bytes / 2)
        let ok = raw.withUnsafeMutableBytes { p -> Bool in
            guard let start = p.baseAddress else { return false }
            return CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: p.count, destination: start) == noErr
        }
        return ok ? raw.map { Float($0) / 32_768 } : []
    }

    private func takeMacSound(_ b: CMSampleBuffer) {
        guard started, !stopping, !paused, !failed, let mixer, CMSampleBufferDataIsReady(b) else { return }
        let time = CMSampleBufferGetPresentationTimeStamp(b)
        guard CMTimeCompare(time, resumedAt) >= 0 else { return }
        guard let f = CMSampleBufferGetFormatDescription(b), let d = CMAudioFormatDescriptionGetStreamBasicDescription(f)?.pointee,
              d.mFormatID == kAudioFormatLinearPCM, d.mFormatFlags & kAudioFormatFlagIsFloat != 0, d.mBitsPerChannel == 32, Int(d.mSampleRate) == Mixer.rate else {
            if !macFormatLogged { macFormatLogged = true; Log.write("system sound came in a form BareCut does not know") }
            return
        }
        let count = CMSampleBufferGetNumSamples(b)
        guard count > 0 else { return }
        var l = [Float](repeating: 0, count: count), r = l
        // While the person talks, the Mac's sound steps back. About a second after the last word it comes up again.
        let goal: Float = micDevice == nil ? 1 : (duckLeft > 0 ? 0.2 : 0.9)
        let from = micDevice == nil ? 1 : macGain
        let to = from + (goal - from) * (goal < from ? 0.18 : 0.035)
        macGain = to
        try? b.withAudioBufferList { list, _ in
            guard let first = list.first, let a = first.mData?.assumingMemoryBound(to: Float.self) else { return }
            // Either one block per side, or both sides in turn in one block.
            let step = max(1, Int(first.mNumberChannels))
            let second = list.count > 1 ? list[1].mData?.assumingMemoryBound(to: Float.self) : nil
            let have = min(count, Int(first.mDataByteSize) / 4 / step)
            for i in 0..<have {
                let gain = from + (to - from) * Float(i) / Float(have)
                let x = a[i * step]
                let y = second.map { $0[i * step] } ?? (step > 1 ? a[i * step + 1] : x)
                macPeak = max(macPeak, abs(x))
                l[i] = x * gain
                r[i] = y * gain
            }
        }
        mixer.add(.mac, l, r, at: place(CMTimeSubtract(time, leftOut)))
        macPieces += 1
    }

    /// Writes the joined sound. It stays a quarter of a second behind, so both sources have arrived by then.
    private func writeMixedSound(upTo time: CMTime, atLeast: Int) {
        guard let mixer, started, let input = audioInput, input.isReadyForMoreMediaData else { return }
        let end = place(time), first = mixer.base
        guard end - first >= atLeast else { return }
        let samples = mixer.take(upTo: end)
        if let piece = soundPiece(samples, at: first) { input.append(piece) }
    }

    private func soundPiece(_ s: [Int16], at index: Int) -> CMSampleBuffer? {
        if soundFormat == nil {
            var d = AudioStreamBasicDescription(mSampleRate: Double(Mixer.rate), mFormatID: kAudioFormatLinearPCM,
                                                mFormatFlags: kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked,
                                                mBytesPerPacket: 4, mFramesPerPacket: 1, mBytesPerFrame: 4, mChannelsPerFrame: 2, mBitsPerChannel: 16, mReserved: 0)
            CMAudioFormatDescriptionCreate(allocator: nil, asbd: &d, layoutSize: 0, layout: nil, magicCookieSize: 0, magicCookie: nil, extensions: nil, formatDescriptionOut: &soundFormat)
        }
        let bytes = s.count * 2
        var made: CMBlockBuffer?
        guard let f = soundFormat, bytes > 0,
              CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: bytes, blockAllocator: nil, customBlockSource: nil,
                                                 offsetToData: 0, dataLength: bytes, flags: kCMBlockBufferAssureMemoryNowFlag, blockBufferOut: &made) == noErr,
              let block = made else { return nil }
        let copied = s.withUnsafeBytes { p -> Bool in
            guard let start = p.baseAddress else { return false }
            return CMBlockBufferReplaceDataBytes(with: start, blockBuffer: block, offsetIntoDestination: 0, dataLength: bytes) == noErr
        }
        guard copied else { return nil }
        var out: CMSampleBuffer?
        let time = CMTimeAdd(startTime, CMTime(value: CMTimeValue(index), timescale: CMTimeScale(Mixer.rate)))
        CMAudioSampleBufferCreateReadyWithPacketDescriptions(allocator: nil, dataBuffer: block, formatDescription: f, sampleCount: s.count / 2,
                                                             presentationTimeStamp: time, packetDescriptions: nil, sampleBufferOut: &out)
        return out
    }

    /// Makes the voice louder while the person talks, and leaves the room quiet when they stop.
    private func liftVoice(_ b: CMSampleBuffer) {
        guard let block = CMSampleBufferGetDataBuffer(b) else { return }
        var length = 0
        var pointer: UnsafeMutablePointer<CChar>?
        guard CMBlockBufferGetDataPointer(block, atOffset: 0, lengthAtOffsetOut: nil, totalLengthOut: &length, dataPointerOut: &pointer) == noErr, let pointer else { return }
        let count = length / 2
        guard count > 0 else { return }
        pointer.withMemoryRebound(to: Int16.self, capacity: count) { p in
            // Take out the low rumble below the voice.
            let keep = 0.98958
            var clean = [Double](repeating: 0, count: count)
            var sum = 0.0, peak = 0.0, loudest = 0
            for i in 0..<count {
                loudest = max(loudest, abs(Int(p[i])))
                let x = Double(p[i]) / 32768
                let y = keep * (lastOut + x - lastIn)
                lastIn = x; lastOut = y
                clean[i] = y; sum += y * y; peak = max(peak, abs(y))
            }
            soundPeak = max(soundPeak, loudest)
            levelLock.lock(); level = max(level, Double(loudest) / 32767); levelLock.unlock()
            let loud = (sum / Double(count)).squareRoot()
            // Learn how loud the empty room is. Anything clearly above that is speech.
            if loud > floorLevel { floorLevel = min(max(floorLevel * 1.0015, 0.0004), 0.02) } else { floorLevel += (max(loud, 0.0004) - floorLevel) * 0.2 }
            if loud > max(floorLevel * 3, 0.0025) {
                talkLeft = 35
                // Four pieces in a row are speech. A single click or a key press is not.
                talkRun += 1
                if talkRun >= 4 { duckLeft = 90 }
                voice += (peak - voice) * (peak > voice ? 0.25 : 0.006)
            } else { talkLeft = max(0, talkLeft - 1); talkRun = 0; duckLeft = max(0, duckLeft - 1) }
            let goal = talkLeft > 0 && voice > 0.004 ? min(max(0.45 / max(voice, 0.02), 1), 8) : 0.8
            let limit = max(0.95 / max(peak, 0.001), 0.5)
            let from = min(lastGain, limit)
            let to = min(lastGain + (goal - lastGain) * (goal > lastGain ? 0.35 : 0.04), limit)
            lastGain = to
            for i in 0..<count {
                let v = clean[i] * (from + (to - from) * Double(i) / Double(count))
                p[i] = Int16(max(-32767, min(32767, v * 32767)))
            }
        }
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        Log.write("macOS stopped the recording: \(error)")
        streamGone = true
        // The person pressed Stop in the Mac's own menu. That is a normal stop, so no warning.
        let byPerson = (error as NSError).code == -3817
        DispatchQueue.main.async { self.onInterrupted?(byPerson ? nil : "macOS stopped the recording. The video up to that moment is saved.") }
    }

    // MARK: Follow a window that moves

    private func localRect(for frame: CGRect) -> CGRect {
        let b = CGDisplayBounds(displayID)
        return frame.offsetBy(dx: -b.minX, dy: -b.minY).intersection(CGRect(origin: .zero, size: b.size))
    }

    /// With the pen on, viewers see only the pen's dot, not the arrow as well.
    func showArrow(_ on: Bool) {
        // Changing the stream while it stops can break the Mac's recording service.
        guard !closing, let stream, config.showsCursor != on else { return }
        config.showsCursor = on
        stream.updateConfiguration(config) { error in if let error { Log.write("arrow: \(error.localizedDescription)") } }
    }

    func followWindow() {
        guard !closing, case .window(let id) = target, let stream, let w = Windows.info(id) else { return }
        let r = localRect(for: w.frame)
        // A full-screen window stays put. Only its pieces move around, for example when the toolbar slides in.
        let screen = CGDisplayBounds(displayID).size
        if config.sourceRect.width >= screen.width * 0.98, r.width >= screen.width * 0.98, abs(r.maxY - config.sourceRect.maxY) < 4 { return }
        guard r.width >= 40, r.height >= 40, r != config.sourceRect else { return }
        config.sourceRect = r
        onRegion?(w.frame)
        stream.updateConfiguration(config) { error in
            if let error { Log.write("follow window: \(error.localizedDescription)") }
        }
    }

    // MARK: Stop

    // MARK: Pause

    /// The paused time is cut out, so the video simply goes on after it.
    func setPaused(_ on: Bool) {
        queue.async {
            guard self.started, on != self.paused else { return }
            let now = CMClockGetTime(self.hostClock)
            if on { self.pausedAt = now } else {
                self.leftOut = CMTimeAdd(self.leftOut, CMTimeSubtract(now, self.pausedAt))
                self.resumedAt = now
            }
            self.paused = on
        }
    }

    /// How loud the microphone was just now, from 0 to 1.
    func takeLevel() -> Double { levelLock.lock(); defer { level = 0; levelLock.unlock() }; return level }

    /// From here on, the video is written.
    func release() { queue.async { self.held = false; self.screenIsNew = true } }

    /// Holds the last picture, so our panels can close without showing in the video.
    func freeze() { closing = true; queue.sync { frozen = true; frozenAt = CMClockGetTime(hostClock) } }

    /// Stops, then returns the finished working file.
    func stop() async throws -> URL {
        // The microphone goes off first, whatever happens next.
        let mic = session
        _ = await waitAtMost(3, "microphone off") { done in DispatchQueue.global().async { mic?.stopRunning(); done() } }
        if let stream, !streamGone {
            _ = await waitAtMost(3, "screen capture off") { done in stream.stopCapture { error in
                if let error { Log.write("stop capture: \(error.localizedDescription)") }
                done()
            } }
        }
        _ = await waitAtMost(45, "finishing the file") { done in
            queue.async {
                self.clockwork?.cancel()
                guard let writer = self.writer, self.started, writer.status == .writing else {
                    self.stopping = true
                    if self.writer?.status == .writing { self.writer?.cancelWriting() }
                    done(); return
                }
                let end = CMTimeSubtract(self.paused ? self.pausedAt : self.frozenAt.isValid ? self.frozenAt : CMClockGetTime(self.hostClock), self.leftOut)
                if let p = self.lastMade, CMTimeCompare(end, self.lastTime) > 0, self.videoInput?.isReadyForMoreMediaData == true, self.adaptor?.append(p, withPresentationTime: end) == true { self.lastTime = end }
                self.writeMixedSound(upTo: self.lastTime, atLeast: 1)
                self.stopping = true
                writer.endSession(atSourceTime: self.lastTime)
                self.videoInput?.markAsFinished()
                self.audioInput?.markAsFinished()
                writer.finishWriting { done() }
            }
        }
        let seconds = started ? CMTimeGetSeconds(CMTimeSubtract(lastTime, startTime)) : 0
        Log.write(String(format: "stopped: %.1f s, %d pictures, %d dropped, %d sound pieces, loudest %d of 32767, slowest picture %.0f ms, status %d", seconds, frames, dropped, soundBuffers, soundPeak, slowest * 1000, writer?.status.rawValue ?? -1))
        if let mixer { Log.write(String(format: "system sound: %d pieces, loudest %.2f, %d late samples, %d jumps", macPieces, macPeak, mixer.late, mixer.jumps)) }
        screenPicture = nil; lastMade = nil
        guard started else { throw AppError("macOS sent no pictures, so there is nothing to save.") }
        return workingURL
    }
}

/// Turns the working file into a normal MP4 in the person's folder, without losing quality.
enum Saver {
    static func save(_ working: URL, to folder: URL) async throws -> URL {
        var lastError: Error = AppError("The video could not be saved.")
        for place in [folder, Places.movies] {
            let out = Places.newVideoURL(in: place)
            do {
                try await export(working, to: out)
                try? FileManager.default.removeItem(at: working)
                await check(out)
                return out
            } catch {
                lastError = error
                Log.write("save to \(place.path) failed: \(error)")
                try? FileManager.default.removeItem(at: out)
            }
        }
        // Last chance: keep the original file rather than lose it.
        let raw = Places.newVideoURL(in: Places.movies).deletingPathExtension().appendingPathExtension("mov")
        do { try FileManager.default.moveItem(at: working, to: raw); return raw } catch { throw lastError }
    }

    private static func export(_ from: URL, to: URL) async throws {
        guard let e = AVAssetExportSession(asset: AVURLAsset(url: from), presetName: AVAssetExportPresetPassthrough) else {
            throw AppError("The video could not be prepared.")
        }
        e.outputURL = to
        e.outputFileType = .mp4
        e.shouldOptimizeForNetworkUse = true
        await e.export()
        guard e.status == .completed else { throw e.error ?? AppError("The video could not be saved.") }
    }

    private static func check(_ url: URL) async {
        let a = AVURLAsset(url: url)
        let length = (try? await a.load(.duration)).map { CMTimeGetSeconds($0) } ?? -1
        let v = (try? await a.loadTracks(withMediaType: .video))?.count ?? 0
        let s = (try? await a.loadTracks(withMediaType: .audio))?.count ?? 0
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.int64Value ?? 0
        Log.write(String(format: "saved %@: %.1f s, %d picture track, %d sound track, %.1f MB", url.lastPathComponent, length, v, s, Double(size) / 1_000_000))
    }

    /// Finishes videos left behind by a crash.
    /// Only files from before `launch`, so a recording that just started is never touched.
    static func rescue(to folder: URL, before launch: Date) async -> [URL] {
        let all = (try? FileManager.default.contentsOfDirectory(at: Places.working, includingPropertiesForKeys: [.creationDateKey])) ?? []
        let left = all.filter { ((try? $0.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? .distantFuture) < launch }
        var out: [URL] = []
        for f in left where f.pathExtension == "mov" {
            let length = (try? await AVURLAsset(url: f).load(.duration)).map { CMTimeGetSeconds($0) } ?? 0
            if length > 0.5 {
                // If saving fails again, the file stays for the next try.
                if let u = try? await save(f, to: folder) { out.append(u); Log.write("rescued \(u.lastPathComponent)") }
            } else { try? FileManager.default.removeItem(at: f); Log.write("removed an empty leftover") }
        }
        return out
    }
}
