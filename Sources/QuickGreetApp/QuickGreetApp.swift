import SwiftUI

@main
struct QuickGreetApp: App {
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
