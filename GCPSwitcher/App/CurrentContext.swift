import Foundation
import Combine

@MainActor
final class CurrentContext: ObservableObject {
    struct Snapshot: Equatable {
        var gcloudConfig: String?
        var kubeContext: String?
        var activeProfile: Profile?
    }

    @Published private(set) var snapshot = Snapshot()
    @Published private(set) var error: Error?
    @Published private(set) var isRefreshing: Bool = false

    private let gcloud: GcloudService
    private let kubectl: KubectlService
    private var profiles: [Profile] = []
    private var refreshTask: Task<Void, Never>?
    private var timer: Timer?

    init(gcloud: GcloudService, kubectl: KubectlService) {
        self.gcloud = gcloud
        self.kubectl = kubectl
    }

    deinit {
        timer?.invalidate()
        refreshTask?.cancel()
    }

    func setProfiles(_ profiles: [Profile]) {
        self.profiles = profiles
        snapshot.activeProfile = Self.match(snapshot: snapshot, profiles: profiles)
    }

    func refresh() {
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            await self?.performRefresh()
        }
    }

    func startAutoRefresh(interval: TimeInterval = 30) {
        stopAutoRefresh()
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refresh()
            }
        }
    }

    func stopAutoRefresh() {
        timer?.invalidate()
        timer = nil
    }

    private func performRefresh() async {
        isRefreshing = true
        defer { isRefreshing = false }

        do {
            async let gcloudName = gcloud.currentConfigurationName()
            async let kubeName = kubectl.currentContextName()
            let (g, k) = try await (gcloudName, kubeName)

            var next = Snapshot(gcloudConfig: g, kubeContext: k, activeProfile: nil)
            next.activeProfile = Self.match(snapshot: next, profiles: profiles)
            snapshot = next
            error = nil
        } catch is CancellationError {
            // Superseded by a newer refresh — silent
        } catch {
            self.error = error
        }
    }

    private static func match(snapshot: Snapshot, profiles: [Profile]) -> Profile? {
        guard let configName = snapshot.gcloudConfig else { return nil }
        return profiles.first { profile in
            guard profile.gcloud.configuration == configName else { return false }
            switch (profile.kubernetes?.context, snapshot.kubeContext) {
            case (nil, nil):
                return true
            case let (profileCtx?, currentCtx?):
                return profileCtx == currentCtx
            default:
                return false
            }
        }
    }
}
