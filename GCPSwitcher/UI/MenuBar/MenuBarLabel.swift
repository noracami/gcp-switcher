import SwiftUI

struct MenuBarLabel: View {
    @ObservedObject var state: AppState

    var body: some View {
        Text(text)
    }

    private var text: String {
        let snapshot = state.currentContext.snapshot
        if let profile = snapshot.activeProfile {
            return "\(profile.emoji) \(profile.name)"
        } else if let config = snapshot.gcloudConfig {
            return "⚪︎ \(config)"
        } else {
            return "⚪︎"
        }
    }
}
