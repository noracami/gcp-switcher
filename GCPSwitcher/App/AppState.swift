import Foundation
import Combine

@MainActor
final class AppState: ObservableObject {
    @Published private(set) var profiles: [Profile] = []
    @Published private(set) var profileLoadError: Error?
    @Published private(set) var switchError: SwitchError?
    @Published private(set) var switchingProfileID: Profile.ID?
    @Published private(set) var pathStatus: PathResolver.Paths = .init()

    var isSwitching: Bool { switchingProfileID != nil }

    let currentContext: CurrentContext
    let profileStore: ProfileStore
    let gcloud: GcloudService
    let kubectl: KubectlService
    let pathResolver: PathResolver

    private let orchestrator: SwitchOrchestrator
    private var cancellables = Set<AnyCancellable>()

    init() {
        let runner = RealCommandRunner()
        let pathResolver = PathResolver(runner: runner)
        let gcloud = GcloudService(runner: runner, pathResolver: pathResolver)
        let kubectl = KubectlService(runner: runner, pathResolver: pathResolver)
        self.gcloud = gcloud
        self.kubectl = kubectl
        self.pathResolver = pathResolver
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
        Task { await refreshPathStatus() }
        currentContext.refresh()
        currentContext.startAutoRefresh()
    }

    func refreshPathStatus() async {
        pathStatus = await pathResolver.paths()
    }

    func recheckPaths() async {
        pathStatus = await pathResolver.refresh()
        currentContext.refresh()
    }

    func setPathOverride(gcloud: URL?, kubectl: URL?) async {
        await pathResolver.setOverride(gcloud: gcloud, kubectl: kubectl)
        await recheckPaths()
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
        guard switchingProfileID == nil else { return }
        switchingProfileID = profile.id
        switchError = nil
        defer {
            switchingProfileID = nil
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

    func importFromGcloud() async throws -> Int {
        let configs = try await gcloud.listConfigurations()
        let now = Date()
        let palette: [(String, String)] = [
            ("🔵", "blue"),
            ("🟢", "green"),
            ("🟡", "yellow"),
            ("🟠", "orange"),
            ("🔴", "red"),
            ("🟣", "purple")
        ]
        let imported = configs.enumerated().map { index, config -> Profile in
            let (emoji, color) = palette[index % palette.count]
            return Profile(
                id: UUID().uuidString,
                name: config.name.prefix(1).uppercased() + config.name.dropFirst(),
                color: color,
                emoji: emoji,
                gcloud: GcloudSettings(
                    configuration: config.name,
                    project: config.project,
                    region: config.region,
                    zone: config.zone
                ),
                kubernetes: nil,
                createdAt: now,
                updatedAt: now
            )
        }
        try saveProfiles(profiles + imported)
        return imported.count
    }
}
