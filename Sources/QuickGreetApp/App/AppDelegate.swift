import AppKit

final class QuickGreetAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        configureApplicationIcon()

        #if DEBUG
        NSApp.setActivationPolicy(.regular)
        #else
        NSApp.setActivationPolicy(.accessory)
        #endif

        NSApp.activate(ignoringOtherApps: true)
    }

    private func configureApplicationIcon() {
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle.main
        #endif

        guard let iconURL = bundle.url(forResource: "QuickGreetIcon", withExtension: "png"),
              let icon = NSImage(contentsOf: iconURL)
        else {
            return
        }

        NSApp.applicationIconImage = icon
    }
}
