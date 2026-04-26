import SwiftUI

@main
struct GCPSwitcherApp: App {
    var body: some Scene {
        MenuBarExtra {
            MenuBarContent()
        } label: {
            Text("🔴 demo")
        }
        .menuBarExtraStyle(.window)
    }
}
