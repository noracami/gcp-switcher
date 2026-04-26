import Foundation

actor PathResolver {
    struct Paths: Equatable {
        var gcloud: URL?
        var kubectl: URL?
    }

    private let runner: CommandRunner
    private var cached: Paths?

    init(runner: CommandRunner) {
        self.runner = runner
    }

    func paths() async -> Paths {
        if let cached, cached.gcloud != nil, cached.kubectl != nil {
            return cached
        }
        let resolved = await detect()
        cached = resolved
        return resolved
    }

    func refresh() async -> Paths {
        let resolved = await detect()
        cached = resolved
        return resolved
    }

    private func detect() async -> Paths {
        async let gcloud = which("gcloud")
        async let kubectl = which("kubectl")
        return await Paths(gcloud: gcloud, kubectl: kubectl)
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
}
