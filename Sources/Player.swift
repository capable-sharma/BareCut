import AppKit
import AVKit

/// The window that opens from the preview: play, trim, Done, delete and share.
@MainActor
final class PlayerWindow: NSObject, NSWindowDelegate {
    private var url: URL
    private let window: NSWindow
    private let view = AVPlayerView()
    private let note = makeLabel("", .zero, size: 13, weight: .medium, color: Look.quiet, align: .center)
    private var buttons: [NSButton] = []
    private var trimmed = false
    private var busy = false
    var onClose: (() -> Void)?

    init(url: URL, picture: NSSize) {
        self.url = url
        let screen = NSScreen.underMouse.visibleFrame
        let room = NSSize(width: screen.width * 0.62, height: screen.height * 0.66)
        let k = min(room.width / max(picture.width, 1), room.height / max(picture.height, 1))
        let size = NSSize(width: max(560, (picture.width * k).rounded()), height: max(280, (picture.height * k).rounded()))
        let bar: CGFloat = 52
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: size.width, height: size.height + bar), styleMask: [.titled, .closable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        super.init()
        window.title = url.lastPathComponent
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = Look.dark
        window.minSize = NSSize(width: 560, height: 330)
        window.delegate = self
        let root = NSView(frame: NSRect(x: 0, y: 0, width: size.width, height: size.height + bar))
        view.frame = NSRect(x: 0, y: 0, width: size.width, height: size.height)
        view.autoresizingMask = [.width, .height]
        view.controlsStyle = .inline
        view.player = AVPlayer(url: url)
        root.addSubview(view)

        var x = size.width - 12
        func add(_ title: String, _ symbol: String?, _ action: Selector, width: CGFloat) {
            let b = NSButton(title: title, target: self, action: action)
            if let symbol, let i = NSImage(systemSymbolName: symbol, accessibilityDescription: title) { b.image = i; b.imagePosition = title.isEmpty ? .imageOnly : .imageLeading }
            b.bezelStyle = .rounded
            x -= width
            b.frame = NSRect(x: x, y: size.height + 11, width: width, height: 30)
            x -= 8
            b.autoresizingMask = [.minXMargin, .minYMargin]
            root.addSubview(b); buttons.append(b)
        }
        add("Done", nil, #selector(done), width: 70)
        add("Share", "square.and.arrow.up", #selector(share(_:)), width: 86)
        add("Delete", "trash", #selector(deleteVideo), width: 88)
        add("Trim", "timeline.selection", #selector(trim), width: 80)
        note.frame = NSRect(x: 80, y: size.height + 17, width: max(80, x - 80), height: 18)
        note.autoresizingMask = [.width, .minYMargin]
        note.stringValue = url.deletingPathExtension().lastPathComponent
        root.addSubview(note)
        window.contentView = root
        window.center()
    }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        view.player?.play()
    }
    func close() { window.close() }
    func windowWillClose(_ notification: Notification) { view.player?.pause(); view.player = nil
        let tell = onClose
        DispatchQueue.main.async { tell?() }
    }
    func windowShouldClose(_ sender: NSWindow) -> Bool { !busy }

    @objc private func trim() {
        guard !busy, view.canBeginTrimming else { note.stringValue = "Wait a moment, then try Trim again."; return }
        view.player?.pause()
        view.beginTrimming { [weak self] result in
            DispatchQueue.main.async {
                guard let self, result == .okButton else { return }
                self.trimmed = true
                self.note.stringValue = "Trimmed. Press Done to save."
            }
        }
    }

    @objc private func share(_ sender: NSButton) {
        view.player?.pause()
        if trimmed { note.stringValue = "Press Done to save the trim first."; return }
        NSSharingServicePicker(items: [url]).show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
    }

    @objc private func deleteVideo() {
        guard !busy else { return }
        view.player?.pause(); view.player = nil
        do {
            try FileManager.default.trashItem(at: url, resultingItemURL: nil)
            Log.write("moved to the Trash: \(url.lastPathComponent)")
            if Settings.lastVideo == url { Settings.lastVideo = nil }
            window.close()
        } catch { view.player = AVPlayer(url: url); note.stringValue = "Could not delete: \(error.localizedDescription)" }
    }

    @objc private func done() {
        guard !busy else { return }
        guard trimmed, let item = view.player?.currentItem else { window.close(); return }
        let from = item.reversePlaybackEndTime.isValid ? item.reversePlaybackEndTime : .zero
        let to = item.forwardPlaybackEndTime.isValid ? item.forwardPlaybackEndTime : item.duration
        busy = true
        buttons.forEach { $0.isEnabled = false }
        note.stringValue = "Saving the trimmed video…"
        view.player?.pause()
        let url = self.url
        Task {
            do {
                try await Self.cut(url, CMTimeRange(start: from, end: to))
                busy = false
                window.close()
            } catch {
                Log.write("trim failed: \(error)")
                busy = false
                buttons.forEach { $0.isEnabled = true }
                note.stringValue = "Could not save the trim. Your video is unchanged."
            }
        }
    }

    /// Makes a new file, so the cut parts are really gone from it. The full video goes to the Trash.
    nonisolated private static func cut(_ url: URL, _ range: CMTimeRange) async throws {
        guard let e = AVAssetExportSession(asset: AVURLAsset(url: url), presetName: AVAssetExportPresetHighestQuality) else { throw AppError("This video cannot be trimmed.") }
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mp4")
        e.outputURL = temp
        e.outputFileType = .mp4
        e.shouldOptimizeForNetworkUse = true
        e.timeRange = range
        await e.export()
        guard e.status == .completed else { throw e.error ?? AppError("The trim could not be saved.") }
        // Copy next to the original first. Only then does the original move.
        let ready = url.deletingLastPathComponent().appendingPathComponent("." + UUID().uuidString + ".mp4")
        try FileManager.default.copyItem(at: temp, to: ready)
        do {
            try FileManager.default.trashItem(at: url, resultingItemURL: nil)
        } catch { try? FileManager.default.removeItem(at: ready); throw error }
        try FileManager.default.moveItem(at: ready, to: url)
        try? FileManager.default.removeItem(at: temp)
        Log.write(String(format: "trimmed %@ to %.1f s", url.lastPathComponent, CMTimeGetSeconds(range.duration)))
    }
}
