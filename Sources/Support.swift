import AppKit
import AVFoundation
import ServiceManagement

/// A plain text log, so problems can be found after a test.
enum Log {
    private static let lock = NSLock()
    private static let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/BareCut.log")
    /// Once the notes pass 1 MB, only the newest part is kept.
    static func trim() {
        lock.lock(); defer { lock.unlock() }
        guard let d = try? Data(contentsOf: url), d.count > 1_000_000 else { return }
        var tail = d.suffix(300_000)
        if let line = tail.firstIndex(of: 10) { tail = tail[tail.index(after: line)...] }
        try? Data(tail).write(to: url)
    }
    static func write(_ text: String) {
        lock.lock(); defer { lock.unlock() }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        guard let data = "\(f.string(from: Date()))  \(text)\n".data(using: .utf8) else { return }
        if let h = try? FileHandle(forWritingTo: url) {
            _ = try? h.seekToEnd(); try? h.write(contentsOf: data); try? h.close()
        } else { try? data.write(to: url) }
    }
}

/// Waits for something, but never forever. macOS sometimes forgets to answer, and the app must not freeze then.
/// Returns false when the time ran out.
func waitAtMost(_ seconds: Double, _ what: String, _ work: (@escaping @Sendable () -> Void) -> Void) async -> Bool {
    final class Once: @unchecked Sendable {
        private let lock = NSLock()
        private var open = true
        func take() -> Bool { lock.lock(); defer { open = false; lock.unlock() }; return open }
    }
    let once = Once()
    return await withCheckedContinuation { (done: CheckedContinuation<Bool, Never>) in
        work { if once.take() { done.resume(returning: true) } }
        DispatchQueue.global().asyncAfter(deadline: .now() + seconds) {
            if once.take() { Log.write("gave up waiting: \(what)"); done.resume(returning: false) }
        }
    }
}

struct AppError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

enum Mode: String { case screen, window, area }
enum Layout: String {
    /// `single` is the screen only, `camera` is the person only.
    case round, box, split, single, camera
    var usesCamera: Bool { self != .single }
    /// Screen and camera can trade places only when both are in the video.
    var canSwitch: Bool { self != .single && self != .camera }
}

enum VideoSize: String, CaseIterable {
    case small, normal
    var title: String { self == .small ? "Small" : "Normal" }
    /// Small: up to 1920 wide, about 24 MB a minute. Normal: up to 2560 wide, about 52 MB a minute.
    var longestSide: CGFloat { self == .small ? 1920 : 2560 }
    var bitsPerPixel: Double { self == .small ? 0.045 : 0.055 }
}

/// The last choices, remembered between launches.
enum Settings {
    private static let d = UserDefaults.standard
    static var mode: Mode {
        get { Mode(rawValue: d.string(forKey: "mode") ?? "") ?? .screen }
        set { d.set(newValue.rawValue, forKey: "mode") }
    }
    static var micOn: Bool {
        get { d.object(forKey: "micOn") == nil ? true : d.bool(forKey: "micOn") }
        set { d.set(newValue, forKey: "micOn") }
    }
    /// The Mac's own sound, for example a video that plays. Off until the person turns it on.
    static var macSound: Bool {
        get { d.bool(forKey: "macSound") }
        set { d.set(newValue, forKey: "macSound") }
    }
    static var micID: String? {
        get { d.string(forKey: "micID") }
        set { d.set(newValue, forKey: "micID") }
    }
    static var layout: Layout {
        get { Layout(rawValue: d.string(forKey: "layout") ?? "") ?? .round }
        set { d.set(newValue.rawValue, forKey: "layout") }
    }
    static var videoSize: VideoSize {
        get { VideoSize(rawValue: d.string(forKey: "videoSize") ?? "") ?? .normal }
        set { d.set(newValue.rawValue, forKey: "videoSize") }
    }
    static var cameraID: String? {
        get { d.string(forKey: "cameraID") }
        set { d.set(newValue, forKey: "cameraID") }
    }
    private static func number(_ key: String, _ normal: Double) -> CGFloat { d.object(forKey: key) == nil ? CGFloat(normal) : CGFloat(d.double(forKey: key)) }
    /// Sizes are shares of the recorded width. Places are 0 to 1, from the top left.
    static var roundSize: CGFloat { get { number("roundSize", 0.15) } set { d.set(Double(newValue), forKey: "roundSize") } }
    static var boxSize: CGFloat { get { number("boxSize", 0.22) } set { d.set(Double(newValue), forKey: "boxSize") } }
    static var bubbleX: CGFloat { get { number("bubbleX", 1) } set { d.set(Double(newValue), forKey: "bubbleX") } }
    static var bubbleY: CGFloat { get { number("bubbleY", 1) } set { d.set(Double(newValue), forKey: "bubbleY") } }
    static var splitSize: CGFloat { get { min(max(number("splitShare", 0.26), 0.18), 0.4) } set { d.set(Double(newValue), forKey: "splitShare") } }
    static var insetSize: CGFloat { get { min(max(number("insetSize", 0.28), 0.18), 0.45) } set { d.set(Double(newValue), forKey: "insetSize") } }
    /// The area in points from the top left of its screen.
    static var area: CGRect? {
        get { d.string(forKey: "area").map { NSRectFromString($0) } }
        set { d.set(newValue.map { NSStringFromRect($0) }, forKey: "area") }
    }
    static var folder: URL {
        get { d.string(forKey: "folder").map { URL(fileURLWithPath: $0, isDirectory: true) } ?? Places.desktop }
        set { d.set(newValue.path, forKey: "folder") }
    }
    static var lastVideo: URL? {
        get { d.string(forKey: "lastVideo").map { URL(fileURLWithPath: $0) } }
        set { d.set(newValue?.path, forKey: "lastVideo") }
    }
    static var askedAboutLogin: Bool {
        get { d.bool(forKey: "askedAboutLogin") }
        set { d.set(newValue, forKey: "askedAboutLogin") }
    }
    /// True once the welcome window was finished or closed. Set only on Macs that started with version 0.9.3 or later.
    static var welcomed: Bool {
        get { d.bool(forKey: "welcomed") }
        set { d.set(newValue, forKey: "welcomed") }
    }
    static var knowsQuit: Bool {
        get { d.bool(forKey: "knowsQuit") }
        set { d.set(newValue, forKey: "knowsQuit") }
    }
    /// Set just before an update goes in by itself, so BareCut comes back without opening its menu.
    static var startQuietly: Bool {
        get { d.bool(forKey: "startQuietly") }
        set { d.set(newValue, forKey: "startQuietly") }
    }
    static var askedForScreen: Bool {
        get { d.bool(forKey: "askedForScreen") }
        set { d.set(newValue, forKey: "askedForScreen") }
    }
}

/// Opens BareCut by itself when the Mac starts, so the red dot is always in the top bar.
enum AtLogin {
    static var isOn: Bool { SMAppService.mainApp.status == .enabled }
    static func set(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            Log.write("open when the Mac starts = \(on), status \(SMAppService.mainApp.status.rawValue)")
        } catch { Log.write("open when the Mac starts failed: \(error.localizedDescription)") }
    }
    /// True when macOS opened BareCut after the Mac started, and not the person.
    static var openedByMac: Bool {
        if let e = NSAppleEventManager.shared().currentAppleEvent, e.eventID == 0x6F61_7070,
           e.paramDescriptor(forKeyword: 0x7072_6474)?.enumCodeValue == 0x6C67_6974 { return true }
        return isOn && ProcessInfo.processInfo.systemUptime < 120
    }
    /// A copy that runs straight from the download cannot keep its permissions.
    static var runsFromDownload: Bool {
        let p = Bundle.main.bundlePath
        return p.hasPrefix("/Volumes/") || p.contains("/AppTranslocation/")
    }
}

/// How much processor time each part of BareCut takes, for the log.
enum Work {
    private static let lock = NSLock()
    private static var spent: [String: UInt64] = [:]
    static var threadNow: UInt64 { clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) }
    static func measure(_ part: String, _ work: () -> Void) {
        let before = threadNow
        work()
        let used = threadNow - before
        lock.lock(); spent[part, default: 0] += used; lock.unlock()
    }
    /// Seconds per part since the last call.
    static func take() -> [String: Double] {
        lock.lock(); defer { spent = [:]; lock.unlock() }
        return spent.mapValues { Double($0) / 1_000_000_000 }
    }
}

/// How hard BareCut works, for the log.
enum Heat {
    static var cpuSeconds: Double {
        var u = rusage()
        getrusage(RUSAGE_SELF, &u)
        return Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1_000_000
    }
    static var mac: String {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: return "normal"
        case .fair: return "warm"
        case .serious: return "hot"
        case .critical: return "very hot"
        @unknown default: return "unknown"
        }
    }
}

enum Places {
    static let home = FileManager.default.homeDirectoryForCurrentUser
    static let desktop = home.appendingPathComponent("Desktop", isDirectory: true)
    static let movies = home.appendingPathComponent("Movies", isDirectory: true)
    static let downloads = home.appendingPathComponent("Downloads", isDirectory: true)
    /// Videos live here while they record. Anything left behind is rescued at the next launch.
    static var working: URL {
        let u = home.appendingPathComponent("Library/Application Support/BareCut/Working", isDirectory: true)
        let fm = FileManager.default
        if !fm.fileExists(atPath: u.path) {
            // The app used to be called "Bare Cut". Bring its folder along, in case a video was left there.
            let support = home.appendingPathComponent("Library/Application Support", isDirectory: true)
            try? fm.moveItem(at: support.appendingPathComponent("Bare Cut"), to: support.appendingPathComponent("BareCut"))
            try? fm.createDirectory(at: u, withIntermediateDirectories: true)
        }
        return u
    }
    static func freeBytes() -> Int64 {
        let v = try? working.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        return v?.volumeAvailableCapacityForImportantUsage ?? Int64.max
    }
    static func newVideoURL(in folder: URL) -> URL {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "d MMM h.mm a"
        let base = "Bare Cut " + f.string(from: Date())
        var url = folder.appendingPathComponent(base + ".mp4"); var n = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = folder.appendingPathComponent("\(base) (\(n)).mp4"); n += 1
        }
        return url
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? CGMainDisplayID()
    }
    static func with(id: CGDirectDisplayID) -> NSScreen? { screens.first { $0.displayID == id } }
    static var underMouse: NSScreen {
        let p = NSEvent.mouseLocation
        return screens.first { NSMouseInRect(p, $0.frame, false) } ?? main ?? screens[0]
    }
    /// From "points from the top left of this screen" to the Mac's own bottom-left coordinates.
    func cocoaRect(fromTopLeft r: CGRect) -> NSRect {
        NSRect(x: frame.minX + r.minX, y: frame.maxY - r.maxY, width: r.width, height: r.height)
    }
}

/// Finds whole windows, the way a person sees them. Coordinates are from the top left of the main screen.
enum Windows {
    struct Info { let id: CGWindowID; let pid: pid_t; let app: String; let frame: CGRect; let layer: Int }

    private static func parse(_ d: [String: Any]) -> Info? {
        guard let id = d[kCGWindowNumber as String] as? NSNumber, let pid = d[kCGWindowOwnerPID as String] as? NSNumber,
              let b = d[kCGWindowBounds as String] as? NSDictionary, let r = CGRect(dictionaryRepresentation: b as CFDictionary) else { return nil }
        if let alpha = d[kCGWindowAlpha as String] as? NSNumber, alpha.doubleValue < 0.05 { return nil }
        return Info(id: id.uint32Value, pid: pid.int32Value, app: d[kCGWindowOwnerName as String] as? String ?? "App", frame: r, layer: (d[kCGWindowLayer as String] as? NSNumber)?.intValue ?? 0)
    }

    /// Normal app windows, front to back, without our own.
    private static func all() -> [Info] {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        return list.compactMap { parse($0) }.filter { $0.layer == 0 && $0.pid != getpid() && $0.frame.width > 80 && $0.frame.height > 20 }
    }

    private static func displays() -> [CGRect] {
        var ids = [CGDirectDisplayID](repeating: 0, count: 8)
        var count: UInt32 = 0
        CGGetActiveDisplayList(8, &ids, &count)
        return ids.prefix(Int(count)).map { CGDisplayBounds($0) }
    }

    /// True when an app on this display is in full screen. Its window then starts at the very top edge,
    /// where a normal window can't go because the menu bar is there.
    static func fullScreenApp(on display: CGDirectDisplayID) -> Bool {
        let screen = CGDisplayBounds(display)
        return all().contains { screen.contains(CGPoint(x: $0.frame.midX, y: $0.frame.midY)) && $0.frame.minY <= screen.minY + 1 && $0.frame.width >= screen.width * 0.98 }
    }

    /// Some apps are built from several pieces. In full screen, Chrome's tabs, address bar and page are
    /// separate windows to macOS. This puts the pieces back together into the window the person sees.
    static func whole(_ w: Info, in list: [Info]) -> Info {
        let mine = list.filter { $0.pid == w.pid }
        let screen = displays().first { $0.contains(CGPoint(x: w.frame.midX, y: w.frame.midY)) } ?? CGDisplayBounds(CGMainDisplayID())
        let near = mine.filter { screen.contains(CGPoint(x: $0.frame.midX, y: $0.frame.midY)) }
        // Full screen: one piece is as wide as the screen and reaches its bottom edge.
        if let main = near.first(where: { $0.frame.width >= screen.width * 0.98 && $0.frame.maxY >= screen.maxY - 3 && $0.frame.height >= screen.height * 0.6 }),
           near.filter({ $0.frame.width >= screen.width * 0.98 }).contains(where: { $0.id == w.id }) || w.frame.height < 130 {
            let r = near.filter { $0.frame.width >= screen.width * 0.5 }.reduce(main.frame) { $0.union($1.frame) }.intersection(screen)
            return Info(id: main.id, pid: w.pid, app: w.app, frame: r, layer: 0)
        }
        // Otherwise join pieces that have the same sides and touch each other.
        var r = w.frame, biggest = w
        for _ in 0..<3 {
            for o in near where abs(o.frame.minX - r.minX) <= 3 && abs(o.frame.width - r.width) <= 3 && o.frame.minY <= r.maxY + 3 && o.frame.maxY >= r.minY - 3 {
                r = r.union(o.frame)
                if o.frame.height > biggest.frame.height { biggest = o }
            }
        }
        // A thin bar that lies inside a bigger window of the same app belongs to that window.
        if r.height < 130, let home = near.first(where: { $0.id != w.id && $0.frame.insetBy(dx: -3, dy: -3).contains(r) && $0.frame.height > 200 }) {
            return Info(id: home.id, pid: w.pid, app: w.app, frame: home.frame, layer: 0)
        }
        return Info(id: biggest.id, pid: w.pid, app: w.app, frame: r, layer: 0)
    }

    static func top(at p: CGPoint) -> Info? {
        let list = all()
        guard let hit = list.first(where: { $0.frame.contains(p) }) else { return nil }
        let w = whole(hit, in: list)
        return w.frame.height > 60 ? w : nil
    }
    /// The window in front, so the right one is usually picked already.
    static func front() -> Info? {
        let list = all()
        return list.lazy.filter { $0.frame.height > 100 }.first.map { whole($0, in: list) }
    }
    static func info(_ id: CGWindowID) -> Info? {
        let list = all()
        return list.first { $0.id == id }.map { whole($0, in: list) }
    }
    /// True when a click lands on the top bar or on one of the Mac's own menus, like the camera menu.
    static func isSystemMenu(at p: CGPoint) -> Bool {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        guard let w = list.lazy.compactMap({ parse($0) }).first(where: { $0.pid != getpid() && $0.frame.contains(p) }) else { return false }
        if w.layer >= 24 { return true }
        let name = NSRunningApplication(processIdentifier: w.pid)?.bundleIdentifier ?? ""
        return name == "com.apple.controlcenter" || name == "com.apple.systemuiserver"
    }
    /// Every window on screen right now, the Mac's own ones too.
    static func everything() -> [Info] {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        return list.compactMap { parse($0) }.filter { $0.pid != getpid() }
    }
    /// True for a question from macOS itself, like "BareCut is requesting to bypass...": a small window from a part of
    /// the system, in the middle of a screen. macOS has no official way to ask whether that question is open.
    static func isMacQuestion(_ w: Info) -> Bool {
        guard (200...460).contains(w.frame.width), (140...600).contains(w.frame.height),
              displays().contains(where: { $0.contains(CGPoint(x: w.frame.midX, y: w.frame.midY)) && abs($0.midX - w.frame.midX) < 40 }) else { return false }
        var path = [CChar](repeating: 0, count: 4_096)
        guard proc_pidpath(w.pid, &path, UInt32(path.count)) > 0 else { return false }
        return String(cString: path).hasPrefix("/System/Library/")
    }
    /// For the log, when a window is picked wrongly.
    static func describe(_ pid: pid_t) -> String {
        all().filter { $0.pid == pid }.prefix(8).map { "\(Int($0.frame.minX)),\(Int($0.frame.minY)) \(Int($0.frame.width))x\(Int($0.frame.height))" }.joined(separator: " | ")
    }
}

enum Mics {
    static var all: [AVCaptureDevice] {
        AVCaptureDevice.DiscoverySession(deviceTypes: [.microphone, .external], mediaType: .audio, position: .unspecified).devices
    }
    static var current: AVCaptureDevice? {
        if let id = Settings.micID, let d = all.first(where: { $0.uniqueID == id }) { return d }
        return AVCaptureDevice.default(for: .audio)
    }
}

enum Cameras {
    static var all: [AVCaptureDevice] {
        AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInWideAngleCamera, .external, .continuityCamera], mediaType: .video, position: .unspecified).devices
    }
    static var current: AVCaptureDevice? {
        if let id = Settings.cameraID, let d = all.first(where: { $0.uniqueID == id }) { return d }
        return AVCaptureDevice.default(for: .video) ?? all.first
    }
}
