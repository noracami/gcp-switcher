import SwiftUI
import AppKit

struct PathSetupView: View {
    @ObservedObject var state: AppState

    @State private var isRechecking: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "wrench.and.screwdriver")
                Text("Set up command-line tools")
                    .font(.headline)
            }
            Text("GCP Switcher needs gcloud and kubectl on PATH.")
                .font(.caption)
                .foregroundStyle(.secondary)

            row(
                name: "gcloud",
                url: state.pathStatus.gcloud,
                installCommand: "brew install --cask google-cloud-sdk"
            )
            row(
                name: "kubectl",
                url: state.pathStatus.kubectl,
                installCommand: "brew install kubectl"
            )

            HStack {
                Button {
                    Task {
                        isRechecking = true
                        defer { isRechecking = false }
                        await state.recheckPaths()
                    }
                } label: {
                    if isRechecking {
                        HStack(spacing: 6) {
                            ProgressView().controlSize(.small)
                            Text("Rechecking…")
                        }
                    } else {
                        Text("Recheck")
                    }
                }
                .controlSize(.small)
                .disabled(isRechecking)

                Spacer()
            }
        }
        .padding(10)
        .background(Color.orange.opacity(0.10))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(Color.orange.opacity(0.30), lineWidth: 1)
        )
        .cornerRadius(8)
    }

    @ViewBuilder
    private func row(name: String, url: URL?, installCommand: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: url == nil ? "xmark.circle.fill" : "checkmark.circle.fill")
                    .foregroundStyle(url == nil ? .red : .green)
                Text(name)
                    .font(.subheadline.bold())
                Spacer()
                if let url {
                    Button("Clear override") {
                        Task {
                            let current = await state.pathResolver.currentOverrides()
                            await state.setPathOverride(
                                gcloud: name == "gcloud" ? nil : current.gcloud,
                                kubectl: name == "kubectl" ? nil : current.kubectl
                            )
                        }
                    }
                    .controlSize(.mini)
                } else {
                    Button("Browse…") {
                        Task { await browseFor(name: name) }
                    }
                    .controlSize(.mini)
                }
            }

            if let url {
                Text(url.path)
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            } else {
                HStack(spacing: 6) {
                    Text(installCommand)
                        .font(.caption2.monospaced())
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Button("Copy") { copyToPasteboard(installCommand) }
                        .controlSize(.mini)
                }
                .padding(6)
                .background(Color.secondary.opacity(0.12))
                .cornerRadius(4)
            }
        }
    }

    @MainActor
    private func browseFor(name: String) async {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.message = "Locate the \(name) executable"
        panel.prompt = "Use this path"
        panel.directoryURL = URL(fileURLWithPath: "/usr/local/bin")
        panel.showsHiddenFiles = true

        let result = panel.runModal()
        guard result == .OK, let url = panel.url else { return }

        let current = await state.pathResolver.currentOverrides()
        await state.setPathOverride(
            gcloud: name == "gcloud" ? url : current.gcloud,
            kubectl: name == "kubectl" ? url : current.kubectl
        )
    }

    private func copyToPasteboard(_ text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
    }
}
