import SwiftUI

struct ProfileEditorView: View {
    @Binding var profile: Profile
    let isNew: Bool
    let isDirty: Bool
    let availableConfigurations: [String]
    let availableContexts: [String]
    let canSave: Bool
    let onSave: () -> Void
    let onCancel: () -> Void

    @State private var hasKubernetes: Bool

    init(
        profile: Binding<Profile>,
        isNew: Bool,
        isDirty: Bool,
        availableConfigurations: [String],
        availableContexts: [String],
        canSave: Bool,
        onSave: @escaping () -> Void,
        onCancel: @escaping () -> Void
    ) {
        self._profile = profile
        self.isNew = isNew
        self.isDirty = isDirty
        self.availableConfigurations = availableConfigurations
        self.availableContexts = availableContexts
        self.canSave = canSave
        self.onSave = onSave
        self.onCancel = onCancel
        self._hasKubernetes = State(initialValue: profile.wrappedValue.kubernetes != nil)
    }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section("Profile") {
                    TextField("Name", text: $profile.name)
                    TextField("Emoji", text: $profile.emoji)
                    TextField("Color", text: $profile.color)
                }

                Section("gcloud") {
                    TextField("Configuration", text: $profile.gcloud.configuration)
                    if !availableConfigurations.isEmpty {
                        Text("Available: \(availableConfigurations.joined(separator: ", "))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    TextField("Project (optional)", text: $profile.gcloud.project.orEmpty)
                    TextField("Region (optional)", text: $profile.gcloud.region.orEmpty)
                    TextField("Zone (optional)", text: $profile.gcloud.zone.orEmpty)
                }

                Section("Kubernetes") {
                    Toggle("Set kubectl context on switch", isOn: $hasKubernetes)
                    if hasKubernetes {
                        TextField("Context", text: kubeContextBinding)
                        if !availableContexts.isEmpty {
                            Text("Available: \(availableContexts.joined(separator: ", "))")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Text("kubectl context will be unset on switch.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                Spacer()
                Button(isNew ? "Cancel" : "Revert", action: onCancel)
                    .keyboardShortcut(.cancelAction)
                    .disabled(!isNew && !isDirty)
                Button(isNew ? "Create" : "Save", action: onSave)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canSave)
            }
            .padding(12)
        }
        .onChange(of: hasKubernetes) { newValue in
            if newValue {
                if profile.kubernetes == nil {
                    profile.kubernetes = KubernetesSettings(
                        context: "",
                        autoFetchCredentials: false
                    )
                }
            } else {
                profile.kubernetes = nil
            }
        }
        .onChange(of: profile.id) { _ in
            hasKubernetes = profile.kubernetes != nil
        }
    }

    private var kubeContextBinding: Binding<String> {
        Binding(
            get: { profile.kubernetes?.context ?? "" },
            set: { newValue in
                profile.kubernetes?.context = newValue
            }
        )
    }
}

private extension Binding where Value == String? {
    var orEmpty: Binding<String> {
        Binding<String>(
            get: { wrappedValue ?? "" },
            set: { newValue in
                wrappedValue = newValue.isEmpty ? nil : newValue
            }
        )
    }
}
