import Foundation
import Combine

@MainActor
final class AppState: ObservableObject {
    @Published private(set) var profiles: [Profile] = []
    @Published private(set) var profileLoadError: Error?

    let currentContext: CurrentContext
    let profileStore: ProfileStore

    private var cancellables = Set<AnyCancellable>()

    init() {
        let runner = RealCommandRunner()
        let pathResolver = PathResolver(runner: runner)
        let gcloud = GcloudService(runner: runner, pathResolver: pathResolver)
        let kubectl = KubectlService(runner: runner, pathResolver: pathResolver)
        self.profileStore = ProfileStore()
        self.currentContext = CurrentContext(gcloud: gcloud, kubectl: kubectl)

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
}
