import Foundation
import Combine

@MainActor
final class AppState: ObservableObject {
    @Published private(set) var profiles: [Profile] = []
    @Published private(set) var profileLoadError: Error?
    @Published private(set) var switchError: SwitchError?
    @Published private(set) var isSwitching: Bool = false

    let currentContext: CurrentContext
    let profileStore: ProfileStore
    let gcloud: GcloudService
    let kubectl: KubectlService

    private let orchestrator: SwitchOrchestrator
    private var cancellables = Set<AnyCancellable>()

    init() {
        let runner = RealCommandRunner()
        let pathResolver = PathResolver(runner: runner)
        let gcloud = GcloudService(runner: runner, pathResolver: pathResolver)
        let kubectl = KubectlService(runner: runner, pathResolver: pathResolver)
        self.gcloud = gcloud
        self.kubectl = kubectl
        self.profileStore = ProfileStore()
        self.currentContext = CurrentContext(gcloud: gcloud, kubectl: kubectl)
        self.orchestrator = SwitchOrchestrator(
            runner: runner,
            pathResolver: pathResolver,
            gcloud: gcloud,
            kubectl: kubectl
        )

        currentContext.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)
    }

    func bootstrap() {
        loadProfiles()
        currentContext.refresh()
        currentContext.startAutoRefresh()
    }

    func loadProfiles() {
        do {
            let loaded = try profileStore.load()
            profiles = loaded
            profileLoadError = nil
            currentContext.setProfiles(loaded)
        } catch {
            profiles = []
            profileLoadError = error
            currentContext.setProfiles([])
        }
    }

    func performSwitch(to profile: Profile) async {
        guard !isSwitching else { return }
        isSwitching = true
        switchError = nil
        defer {
            isSwitching = false
            currentContext.refresh()
        }

        do {
            try await orchestrator.performSwitch(to: profile)
        } catch let error as SwitchError {
            switchError = error
        } catch {
            switchError = .preflightCheckFailed(underlying: error)
        }
    }

    func dismissSwitchError() {
        switchError = nil
    }

    func saveProfiles(_ profiles: [Profile]) throws {
        try profileStore.save(profiles)
        self.profiles = profiles
        currentContext.setProfiles(profiles)
    }
}
