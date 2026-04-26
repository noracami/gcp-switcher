import SwiftUI

struct MenuBarContent: View {
    @ObservedObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            currentSection

            if let error = state.currentContext.error {
                Text(errorMessage(for: error))
                    .font(.caption)
                    .foregroundStyle(.red)
                    .lineLimit(3)
            }

            if let switchError = state.switchError {
                Text(switchErrorMessage(for: switchError))
                    .font(.caption)
                    .foregroundStyle(.red)
                    .lineLimit(3)
            }

            if !state.profiles.isEmpty {
                Divider()
                profileListSection
            } else {
                Divider()
                Text("No profiles configured yet.")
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
        .frame(width: 320, alignment: .leading)
        .onAppear {
            state.currentContext.refresh()
        }
    }

    @ViewBuilder
    private var currentSection: some View {
        Text("CURRENT")
            .font(.caption)
            .foregroundStyle(.secondary)

        let snapshot = state.currentContext.snapshot
        if let profile = snapshot.activeProfile {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(profile.emoji) \(profile.name)")
                    .font(.headline)
                if let project = profile.gcloud.project {
                    Text(project)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text(snapshot.gcloudConfig == nil ? "—" : "Unmatched")
                    .font(.headline)
                Text("gcloud: \(snapshot.gcloudConfig ?? "(none)")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("kube: \(snapshot.kubeContext ?? "(none)")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var profileListSection: some View {
        Text("PROFILES")
            .font(.caption)
            .foregroundStyle(.secondary)

        ForEach(state.profiles) { profile in
            Button {
                Task { await state.performSwitch(to: profile) }
            } label: {
                HStack {
                    Text("\(profile.emoji) \(profile.name)")
                    Spacer()
                    if state.currentContext.snapshot.activeProfile?.id == profile.id {
                        Image(systemName: "checkmark")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(state.isSwitching)
        }
    }

    private func errorMessage(for error: Error) -> String {
        if let serviceError = error as? ServiceError {
            switch serviceError {
            case .binaryNotFound(let name):
                return "\(name) not found on PATH"
            case .commandFailed(let stderr, _):
                return stderr.split(separator: "\n").first.map(String.init) ?? "Command failed"
            case .parseFailed:
                return "Failed to parse command output"
            }
        }
        return error.localizedDescription
    }

    private func switchErrorMessage(for error: SwitchError) -> String {
        switch error {
        case .binaryNotFound(let name):
            return "\(name) not found on PATH"
        case .gcloudConfigurationNotFound(let name, _):
            return "gcloud configuration '\(name)' not found"
        case .kubeContextNotFound(let name, _):
            return "kube context '\(name)' not found"
        case .preflightCheckFailed:
            return "Preflight check failed"
        case .applyFailed(let step, _, let stderr):
            let firstLine = stderr.split(separator: "\n").first.map(String.init) ?? "?"
            return "\(step.description): \(firstLine)"
        }
    }
}
