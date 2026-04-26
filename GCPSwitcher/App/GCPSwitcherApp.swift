import SwiftUI

@main
struct GCPSwitcherApp: App {
    @StateObject private var state: AppState

    init() {
        let state = AppState()
        state.bootstrap()
        _state = StateObject(wrappedValue: state)
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarContent(state: state)
        } label: {
            MenuBarLabel(state: state)
        }
        .menuBarExtraStyle(.window)

        Window("Manage Profiles", id: "manage-profiles") {
            ManageProfilesView(state: state)
        }
        .windowResizability(.contentMinSize)
    }
}
