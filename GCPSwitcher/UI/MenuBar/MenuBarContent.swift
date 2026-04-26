import SwiftUI

struct MenuBarContent: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("CURRENT")
                .font(.caption)
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 2) {
                Text("🔴 demo")
                    .font(.headline)
                Text("scaffold — no profile data yet")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            Button("Quit GCP Switcher") {
                NSApp.terminate(nil)
            }
            .keyboardShortcut("q")
        }
        .padding(14)
        .frame(width: 300, alignment: .leading)
    }
}

#Preview {
    MenuBarContent()
}
