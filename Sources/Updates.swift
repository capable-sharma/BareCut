import AppKit
import Sparkle

/// New versions. Looks on BareCut's own website once a day, downloads a new version by itself, and puts it in while nobody is using BareCut.
/// Sparkle (an open-source library, in `Vendor`) does the download, checks the signature and replaces the app.
@MainActor
final class Updates: NSObject, SPUUpdaterDelegate {
    /// True while a recording runs or is being saved. Nothing about updates may happen then.
    private let isBusy: () -> Bool
    private var controller: SPUStandardUpdaterController?
    /// An update the person started themselves, waiting for a recording to end.
    private var waitingInstall: (() -> Void)?
    /// An update that came by itself, waiting for a quiet moment.
    private var quietInstall: (() -> Void)?

    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }
    /// The build scripts add both values. A copy built without them simply has no updates.
    private static var isSetUp: Bool {
        let have = { (key: String) in !((Bundle.main.object(forInfoDictionaryKey: key) as? String) ?? "").isEmpty }
        return have("SUFeedURL") && have("SUPublicEDKey")
    }

    init?(isBusy: @escaping () -> Bool) {
        guard Self.isSetUp else { Log.write("updates: not set up in this copy"); return nil }
        self.isBusy = isBusy
        super.init()
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self, userDriverDelegate: nil)
        Log.write("updates: on, version \(Self.version)")
    }

    func check() {
        // Already downloaded: put it in right away.
        if let go = quietInstall, !isBusy() { quietInstall = nil; go(); return }
        controller?.checkForUpdates(nil)
    }

    /// Called when a recording has been saved. An update that waited for it goes on.
    func recordingEnded() {
        guard let go = waitingInstall, !isBusy() else { return }
        waitingInstall = nil
        go()
    }

    /// Called often. `isQuiet` is true when no window of BareCut is open and nobody has touched the Mac for a while.
    /// If the Mac never gets a quiet moment, the update goes in when BareCut quits.
    func installIfWaiting(isQuiet: @autoclosure () -> Bool) {
        guard let go = quietInstall, isQuiet() else { return }
        quietInstall = nil
        Settings.startQuietly = true
        Log.write("updates: installing by itself")
        go()
    }

    func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem, immediateInstallationBlock immediateInstallHandler: @escaping () -> Void) -> Bool {
        Log.write("updates: \(item.displayVersionString) is downloaded and waits for a quiet moment")
        quietInstall = immediateInstallHandler
        return true
    }
    func updater(_ updater: SPUUpdater, mayPerform updateCheck: SPUUpdateCheck) throws {
        guard isBusy() else { return }
        throw NSError(domain: "BareCut", code: 1, userInfo: [NSLocalizedDescriptionKey: "BareCut is recording. Check for updates after the video is saved."])
    }
    func updater(_ updater: SPUUpdater, shouldPostponeRelaunchForUpdate item: SUAppcastItem, untilInvokingBlock installHandler: @escaping () -> Void) -> Bool {
        guard isBusy() else { return false }
        Log.write("updates: \(item.displayVersionString) waits for the recording to end")
        waitingInstall = installHandler
        return true
    }
    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) { Log.write("updates: found \(item.displayVersionString)") }
    func updaterDidNotFindUpdate(_ updater: SPUUpdater, error: Error) { Log.write("updates: nothing new") }
    func updater(_ updater: SPUUpdater, willInstallUpdate item: SUAppcastItem) { Log.write("updates: installing \(item.displayVersionString)") }
    func updater(_ updater: SPUUpdater, didAbortWithError error: Error) { Log.write("updates: stopped, \(error)") }
}
