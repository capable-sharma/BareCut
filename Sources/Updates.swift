import AppKit
import Sparkle

/// New versions. Asks BareCut's own website once a day, shows what is new, and installs only after the person says yes.
/// Sparkle (an open-source library, in `Vendor`) does the download, checks the signature and replaces the app.
@MainActor
final class Updates: NSObject, SPUUpdaterDelegate {
    /// True while a recording runs or is being saved. Nothing about updates may happen then.
    private let isBusy: () -> Bool
    private var controller: SPUStandardUpdaterController?
    private var waitingInstall: (() -> Void)?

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

    func check() { controller?.checkForUpdates(nil) }

    /// Called when a recording has been saved. An update that waited for it goes on.
    func recordingEnded() {
        guard let go = waitingInstall, !isBusy() else { return }
        waitingInstall = nil
        go()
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
