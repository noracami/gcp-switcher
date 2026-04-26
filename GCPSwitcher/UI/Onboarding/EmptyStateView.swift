import SwiftUI

struct EmptyStateView: View {
    @ObservedObject var state: AppState
    let onAddEmpty: () -> Void

    @State private var availableCount: Int? = nil
    @State private var isImporting: Bool = false
    @State private var loadError: String?
    @State private var importError: String?

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.crop.rectangle.stack")
                .font(.system(size: 56))
                .foregroundStyle(.secondary)

            VStack(spacing: 4) {
                Text("No profiles yet")
                    .font(.title2.bold())
                Text("Import your existing gcloud configurations or start from scratch.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            HStack(spacing: 8) {
                Button {
                    Task { await runImport() }
                } label: {
                    if isImporting {
                        HStack(spacing: 6) {
                            ProgressView().controlSize(.small)
                            Text("Importing…")
                        }
                    } else if let count = availableCount, count > 0 {
                        Text("Import \(count) gcloud configuration\(count == 1 ? "" : "s")")
                    } else {
                        Text("Import from gcloud")
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(isImporting || (availableCount ?? 0) == 0)

                Button("Add empty profile", action: onAddEmpty)
                    .disabled(isImporting)
            }

            if let loadError {
                Text(loadError)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let importError {
                Text(importError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task {
            await loadCount()
        }
    }

    private func loadCount() async {
        do {
            let configs = try await state.gcloud.listConfigurations()
            availableCount = configs.count
            loadError = configs.isEmpty
                ? "No gcloud configurations found. Create one with: gcloud config configurations create <name>"
                : nil
        } catch {
            availableCount = 0
            loadError = "Couldn't list gcloud configurations (\(String(describing: error)))."
        }
    }

    private func runImport() async {
        isImporting = true
        importError = nil
        defer { isImporting = false }
        do {
            _ = try await state.importFromGcloud()
        } catch {
            importError = "Import failed: \(String(describing: error))"
        }
    }
}
