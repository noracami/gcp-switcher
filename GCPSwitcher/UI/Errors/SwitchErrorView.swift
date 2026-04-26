import SwiftUI
import AppKit

struct SwitchErrorView: View {
    let error: SwitchError
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                Text(title)
                    .font(.subheadline.bold())
                Spacer()
                Button(action: onDismiss) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let command = recoveryCommand {
                VStack(alignment: .leading, spacing: 6) {
                    Text(command)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                        .lineLimit(3)
                        .truncationMode(.middle)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    HStack(spacing: 6) {
                        Button("Copy") {
                            copyToPasteboard(command)
                        }
                        .controlSize(.small)

                        Button("Open in Terminal") {
                            copyToPasteboard(command)
                            runInTerminal(command)
                        }
                        .controlSize(.small)
                    }
                }
                .padding(8)
                .background(Color.secondary.opacity(0.12))
                .cornerRadius(6)
            }
        }
        .padding(10)
        .background(Color.red.opacity(0.08))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(Color.red.opacity(0.25), lineWidth: 1)
        )
        .cornerRadius(8)
    }

    private var title: String {
        switch error {
        case .binaryNotFound(let name):
            return "\(name) not found on PATH"
        case .gcloudConfigurationNotFound(let name, _):
            return "Configuration '\(name)' doesn't exist"
        case .kubeContextNotFound(let name, _):
            return "Kube context '\(name)' doesn't exist"
        case .preflightCheckFailed:
            return "Preflight check failed"
        case .applyFailed(let step, _, _):
            return "Failed to \(step.description)"
        }
    }

    private var detail: String {
        switch error {
        case .binaryNotFound(let name):
            return "GCP Switcher couldn't find \(name). Install it, then quit and reopen the app."
        case .gcloudConfigurationNotFound(_, let available):
            return available.isEmpty
                ? "No gcloud configurations exist yet."
                : "Available configurations: \(available.joined(separator: ", "))."
        case .kubeContextNotFound(_, let available):
            return available.isEmpty
                ? "No kube contexts in ~/.kube/config."
                : "Available contexts: \(available.joined(separator: ", "))."
        case .preflightCheckFailed(let underlying):
            return String(describing: underlying)
        case .applyFailed(_, let completed, let stderr):
            let progress: String
            if completed.isEmpty {
                progress = "Nothing was applied."
            } else {
                progress = "Already applied: \(completed.map(\.description).joined(separator: ", "))."
            }
            let firstLine = stderr.split(separator: "\n").first.map(String.init) ?? ""
            return firstLine.isEmpty ? progress : "\(progress) \(firstLine)"
        }
    }

    private var recoveryCommand: String? {
        switch error {
        case .binaryNotFound(let name):
            return name == "gcloud"
                ? "brew install --cask google-cloud-sdk"
                : "brew install kubectl"
        case .gcloudConfigurationNotFound(let name, _):
            return "gcloud config configurations create \(name)"
        case .kubeContextNotFound(let name, _):
            return gkeFetchCommand(forContext: name)
        case .preflightCheckFailed:
            return nil
        case .applyFailed(let step, _, _):
            return step.recoveryCommand
        }
    }

    private func gkeFetchCommand(forContext name: String) -> String? {
        guard name.hasPrefix("gke_") else { return nil }
        let parts = name.split(separator: "_").map(String.init)
        guard parts.count >= 4 else { return nil }
        let project = parts[1]
        let location = parts[2]
        let cluster = parts[3...].joined(separator: "_")
        return "gcloud container clusters get-credentials \(cluster) --project \(project) --location \(location)"
    }

    private func copyToPasteboard(_ text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
    }

    private func runInTerminal(_ command: String) {
        let escaped = command
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let source = """
        tell application "Terminal"
            activate
            do script "\(escaped)"
        end tell
        """
        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
    }
}
