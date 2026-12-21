import AppKit

// BareCut starts here.
// The welcome window starts a second copy with this word, only to ask macOS whether the screen may be recorded now.
if CommandLine.arguments.contains("--screen-check") {
    print(CGPreflightScreenCaptureAccess() ? "yes" : "no")
    exit(0)
}
MainActor.assumeIsolated {
    let app = NSApplication.shared
    let controller = AppController()
    app.delegate = controller
    app.setActivationPolicy(.regular)
    withExtendedLifetime(controller) { app.run() }
}
