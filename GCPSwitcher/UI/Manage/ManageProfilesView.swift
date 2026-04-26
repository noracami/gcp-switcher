import SwiftUI

struct ManageProfilesView: View {
    @ObservedObject var state: AppState

    @State private var selectedID: Profile.ID?
    @State private var draft: Profile?
    @State private var isNew: Bool = false
    @State private var availableConfigurations: [String] = []
    @State private var availableContexts: [String] = []
    @State private var saveError: Error?

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                sidebar
                    .frame(width: 220)
                Divider()
                detail
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            if let saveError {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                    Text("Could not save profile: \(String(describing: saveError))")
                        .font(.caption)
                        .lineLimit(2)
                    Spacer()
                    Button("Dismiss") { self.saveError = nil }
                        .controlSize(.small)
                }
                .padding(8)
                .background(Color.red.opacity(0.12))
            }
        }
        .frame(minWidth: 720, minHeight: 480)
        .task {
            await loadAvailable()
        }
        .onChange(of: selectedID) { newID in
            if isNew { return }
            if let id = newID {
                draft = state.profiles.first(where: { $0.id == id })
            } else {
                draft = nil
            }
        }
        .onChange(of: state.profiles) { _ in
            if isNew { return }
            if let id = selectedID {
                draft = state.profiles.first(where: { $0.id == id })
            }
        }
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            List(selection: $selectedID) {
                ForEach(state.profiles) { profile in
                    HStack {
                        Text("\(profile.emoji) \(profile.name)")
                        Spacer()
                        if state.currentContext.snapshot.activeProfile?.id == profile.id {
                            Image(systemName: "checkmark")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tag(profile.id as Profile.ID?)
                }
            }
            .listStyle(.sidebar)

            Divider()

            HStack(spacing: 4) {
                Button {
                    startNew()
                } label: {
                    Image(systemName: "plus")
                }
                .buttonStyle(.borderless)
                .help("Add profile")

                Button {
                    deleteSelected()
                } label: {
                    Image(systemName: "minus")
                }
                .buttonStyle(.borderless)
                .disabled(selectedID == nil || isNew)
                .help("Delete profile")

                Spacer()
            }
            .padding(8)
        }
    }

    @ViewBuilder
    private var detail: some View {
        if let _ = draft {
            ProfileEditorView(
                profile: Binding(
                    get: { draft ?? placeholderProfile },
                    set: { draft = $0 }
                ),
                isNew: isNew,
                isDirty: isDirty,
                availableConfigurations: availableConfigurations,
                availableContexts: availableContexts,
                canSave: canSave,
                onSave: save,
                onCancel: cancel
            )
        } else {
            VStack(spacing: 12) {
                Image(systemName: "person.crop.rectangle")
                    .font(.system(size: 48))
                    .foregroundStyle(.secondary)
                Text(state.profiles.isEmpty ? "No profiles yet" : "Select a profile or add a new one")
                    .foregroundStyle(.secondary)
                if state.profiles.isEmpty {
                    Button("Add profile") { startNew() }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var canSave: Bool {
        guard let draft else { return false }
        if draft.name.trimmingCharacters(in: .whitespaces).isEmpty { return false }
        if draft.gcloud.configuration.trimmingCharacters(in: .whitespaces).isEmpty { return false }
        if let kube = draft.kubernetes,
           kube.context.trimmingCharacters(in: .whitespaces).isEmpty { return false }
        return true
    }

    private var isDirty: Bool {
        guard let draft, !isNew else { return false }
        guard let saved = state.profiles.first(where: { $0.id == draft.id }) else { return true }
        return !equalIgnoringTimestamps(draft, saved)
    }

    private func equalIgnoringTimestamps(_ a: Profile, _ b: Profile) -> Bool {
        a.id == b.id
            && a.name == b.name
            && a.color == b.color
            && a.emoji == b.emoji
            && a.gcloud == b.gcloud
            && a.kubernetes == b.kubernetes
    }

    private var placeholderProfile: Profile {
        Profile(
            id: "",
            name: "",
            color: "blue",
            emoji: "🔵",
            gcloud: GcloudSettings(configuration: ""),
            kubernetes: nil,
            createdAt: Date(),
            updatedAt: Date()
        )
    }

    private func startNew() {
        let now = Date()
        draft = Profile(
            id: UUID().uuidString,
            name: "New Profile",
            color: "blue",
            emoji: "🔵",
            gcloud: GcloudSettings(configuration: ""),
            kubernetes: nil,
            createdAt: now,
            updatedAt: now
        )
        isNew = true
        selectedID = nil
    }

    private func save() {
        guard var draft else { return }
        draft.updatedAt = Date()

        var profiles = state.profiles
        if isNew {
            profiles.append(draft)
        } else if let idx = profiles.firstIndex(where: { $0.id == draft.id }) {
            profiles[idx] = draft
        } else {
            profiles.append(draft)
        }

        do {
            try state.saveProfiles(profiles)
            isNew = false
            selectedID = draft.id
            self.draft = draft
        } catch {
            saveError = error
        }
    }

    private func cancel() {
        if isNew {
            draft = nil
            isNew = false
        } else if let id = selectedID {
            draft = state.profiles.first(where: { $0.id == id })
        }
    }

    private func deleteSelected() {
        guard let id = selectedID else { return }
        var profiles = state.profiles
        profiles.removeAll { $0.id == id }
        do {
            try state.saveProfiles(profiles)
            draft = nil
            selectedID = nil
        } catch {
            saveError = error
        }
    }

    private func loadAvailable() async {
        if let configs = try? await state.gcloud.listConfigurations() {
            availableConfigurations = configs.map(\.name)
        }
        if let contexts = try? await state.kubectl.listContexts() {
            availableContexts = contexts
        }
    }
}
