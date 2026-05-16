import SwiftUI

@main
struct QuickGreetApp: App {
    @NSApplicationDelegateAdaptor(QuickGreetAppDelegate.self) private var appDelegate
    @State private var appState = Bootstrap.makeAppState()

    var body: some Scene {
        MenuBarExtra("QuickGreet", systemImage: appState.badgeCount > 0 ? "sparkles" : "checkmark.circle") {
            MenuBarPopoverView(appState: appState)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(appState: appState)
        }
    }
}
