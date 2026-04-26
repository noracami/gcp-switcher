import Foundation

struct GcloudConfiguration: Codable, Hashable {
    let name: String
    let isActive: Bool
    let properties: Properties?

    struct Properties: Codable, Hashable {
        let core: Core?
        let compute: Compute?

        struct Core: Codable, Hashable {
            let account: String?
            let project: String?
        }

        struct Compute: Codable, Hashable {
            let region: String?
            let zone: String?
        }
    }

    var account: String? { properties?.core?.account }
    var project: String? { properties?.core?.project }
    var region: String? { properties?.compute?.region }
    var zone: String? { properties?.compute?.zone }
}

struct GcloudService {
    let runner: CommandRunner
    let pathResolver: PathResolver

    func listConfigurations() async throws -> [GcloudConfiguration] {
        let url = try await resolveBinary()
        let result = try await runner.run(
            url.path,
            args: ["config", "configurations", "list", "--format=json"]
        )
        guard result.exitCode == 0 else {
            throw ServiceError.commandFailed(stderr: result.stderr, exitCode: result.exitCode)
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        do {
            return try decoder.decode([GcloudConfiguration].self, from: Data(result.stdout.utf8))
        } catch {
            throw ServiceError.parseFailed(reason: String(describing: error))
        }
    }

    func currentConfigurationName() async throws -> String? {
        let configs = try await listConfigurations()
        return configs.first(where: { $0.isActive })?.name
    }

    private func resolveBinary() async throws -> URL {
        guard let url = await pathResolver.paths().gcloud else {
            throw ServiceError.binaryNotFound(name: "gcloud")
        }
        return url
    }
}
