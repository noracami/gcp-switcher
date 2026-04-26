import Foundation

struct KubectlService {
    let runner: CommandRunner
    let pathResolver: PathResolver

    func currentContextName() async throws -> String? {
        let url = try await resolveBinary()
        let result = try await runner.run(
            url.path,
            args: ["config", "current-context"]
        )
        guard result.exitCode == 0 else {
            return nil
        }
        let trimmed = result.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    func listContexts() async throws -> [String] {
        let url = try await resolveBinary()
        let result = try await runner.run(
            url.path,
            args: ["config", "get-contexts", "-o", "name"]
        )
        guard result.exitCode == 0 else {
            throw ServiceError.commandFailed(stderr: result.stderr, exitCode: result.exitCode)
        }
        return result.stdout
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private func resolveBinary() async throws -> URL {
        guard let url = await pathResolver.paths().kubectl else {
            throw ServiceError.binaryNotFound(name: "kubectl")
        }
        return url
    }
}
