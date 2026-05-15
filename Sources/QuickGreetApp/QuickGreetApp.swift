import SwiftUI
import QuickGreetCore

@main
struct QuickGreetApp: App {
    var body: some Scene {
        MenuBarExtra("QuickGreet", systemImage: "sparkles") {
            Text("QuickGreet is starting")
                .padding()
        }
        .menuBarExtraStyle(.window)
    }
}
