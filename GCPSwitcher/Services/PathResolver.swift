import Foundation

actor PathResolver {
    struct Paths: Equatable {
        var gcloud: URL?
        var kubectl: URL?

        var isReady: Bool { gcloud != nil && kubectl != nil }
    }

    private static let gcloudOverrideKey = "PathOverride.gcloud"
    private static let kubectlOverrideKey = "PathOverride.kubectl"

    private let runner: CommandRunner
    private let defaults: UserDefaults
    private var cached: Paths?
    private var overrides: Paths

    init(runner: CommandRunner, defaults: UserDefaults = .standard) {
        self.runner = runner
        self.defaults = defaults
        self.overrides = Paths(
            gcloud: defaults.string(forKey: Self.gcloudOverrideKey).flatMap(Self.urlIfFileExists),
            kubectl: defaults.string(forKey: Self.kubectlOverrideKey).flatMap(Self.urlIfFileExists)
        )
    }

    func paths() async -> Paths {
        if let cached, cached.isReady { return cached }
        let resolved = await detect()
        cached = resolved
        return resolved
    }

    func refresh() async -> Paths {
        cached = nil
        let resolved = await detect()
        cached = resolved
        return resolved
    }

    func setOverride(gcloud: URL?, kubectl: URL?) {
        overrides = Paths(gcloud: gcloud, kubectl: kubectl)
        defaults.set(gcloud?.path, forKey: Self.gcloudOverrideKey)
        defaults.set(kubectl?.path, forKey: Self.kubectlOverrideKey)
        cached = nil
    }

    func currentOverrides() -> Paths {
        overrides
    }

    private func detect() async -> Paths {
        async let detectedGcloud = which("gcloud")
        async let detectedKubectl = which("kubectl")
        let detected = await Paths(gcloud: detectedGcloud, kubectl: detectedKubectl)
        return Paths(
            gcloud: overrides.gcloud ?? detected.gcloud,
            kubectl: overrides.kubectl ?? detected.kubectl
        )
    }

    private func which(_ binary: String) async -> URL? {
        do {
            let result = try await runner.run(
                "/bin/zsh",
                args: ["-l", "-i", "-c", #"command -v "$1""#, "_", binary]
            )
            let path = result.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
            guard result.exitCode == 0, path.hasPrefix("/") else { return nil }
            return URL(fileURLWithPath: path)
        } catch {
            return nil
        }
    }

    private static func urlIfFileExists(_ path: String) -> URL? {
        guard FileManager.default.isExecutableFile(atPath: path) else { return nil }
        return URL(fileURLWithPath: path)
    }
}
