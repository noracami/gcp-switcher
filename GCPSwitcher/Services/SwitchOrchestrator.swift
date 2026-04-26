import Foundation

enum ApplyStep: Equatable {
    case activateConfiguration(String)
    case setProject(String)
    case setRegion(String)
    case setZone(String)
    case useKubeContext(String)
    case unsetKubeContext

    var description: String {
        switch self {
        case .activateConfiguration(let name): return "activate \(name)"
        case .setProject(let value): return "set project \(value)"
        case .setRegion(let value): return "set region \(value)"
        case .setZone(let value): return "set zone \(value)"
        case .useKubeContext(let value): return "use kube context \(value)"
        case .unsetKubeContext: return "unset kube context"
        }
    }

    var recoveryCommand: String {
        switch self {
        case .activateConfiguration(let name): return "gcloud config configurations activate \(name)"
        case .setProject(let value): return "gcloud config set project \(value)"
        case .setRegion(let value): return "gcloud config set compute/region \(value)"
        case .setZone(let value): return "gcloud config set compute/zone \(value)"
        case .useKubeContext(let value): return "kubectl config use-context \(value)"
        case .unsetKubeContext: return "kubectl config unset current-context"
        }
    }
}

enum SwitchError: Error {
    case binaryNotFound(name: String)
    case gcloudConfigurationNotFound(name: String, available: [String])
    case kubeContextNotFound(name: String, available: [String])
    case preflightCheckFailed(underlying: Error)
    case applyFailed(failedStep: ApplyStep, completedSteps: [ApplyStep], stderr: String)
}

struct SwitchOrchestrator {
    let runner: CommandRunner
    let pathResolver: PathResolver
    let gcloud: GcloudService
    let kubectl: KubectlService

    func performSwitch(to profile: Profile) async throws {
        let paths = try await preflight(profile: profile)
        try await apply(profile: profile, paths: paths)
    }

    private func preflight(profile: Profile) async throws -> PathResolver.Paths {
        let paths = await pathResolver.paths()
        guard paths.gcloud != nil else { throw SwitchError.binaryNotFound(name: "gcloud") }
        guard paths.kubectl != nil else { throw SwitchError.binaryNotFound(name: "kubectl") }

        let configs: [GcloudConfiguration]
        do {
            configs = try await gcloud.listConfigurations()
        } catch {
            throw SwitchError.preflightCheckFailed(underlying: error)
        }
        guard configs.contains(where: { $0.name == profile.gcloud.configuration }) else {
            throw SwitchError.gcloudConfigurationNotFound(
                name: profile.gcloud.configuration,
                available: configs.map(\.name)
            )
        }

        if let ctx = profile.kubernetes?.context {
            let contexts: [String]
            do {
                contexts = try await kubectl.listContexts()
            } catch {
                throw SwitchError.preflightCheckFailed(underlying: error)
            }
            guard contexts.contains(ctx) else {
                throw SwitchError.kubeContextNotFound(name: ctx, available: contexts)
            }
        }

        return paths
    }

    private func apply(profile: Profile, paths: PathResolver.Paths) async throws {
        guard let gcloudURL = paths.gcloud else { throw SwitchError.binaryNotFound(name: "gcloud") }
        guard let kubectlURL = paths.kubectl else { throw SwitchError.binaryNotFound(name: "kubectl") }

        var completed: [ApplyStep] = []

        try await exec(
            gcloudURL,
            step: .activateConfiguration(profile.gcloud.configuration),
            args: ["config", "configurations", "activate", profile.gcloud.configuration],
            completed: &completed
        )

        if let project = profile.gcloud.project {
            try await exec(
                gcloudURL,
                step: .setProject(project),
                args: ["config", "set", "project", project],
                completed: &completed
            )
        }

        if let region = profile.gcloud.region {
            try await exec(
                gcloudURL,
                step: .setRegion(region),
                args: ["config", "set", "compute/region", region],
                completed: &completed
            )
        }

        if let zone = profile.gcloud.zone {
            try await exec(
                gcloudURL,
                step: .setZone(zone),
                args: ["config", "set", "compute/zone", zone],
                completed: &completed
            )
        }

        if let ctx = profile.kubernetes?.context {
            try await exec(
                kubectlURL,
                step: .useKubeContext(ctx),
                args: ["config", "use-context", ctx],
                completed: &completed
            )
        } else {
            try await exec(
                kubectlURL,
                step: .unsetKubeContext,
                args: ["config", "unset", "current-context"],
                completed: &completed
            )
        }
    }

    private func exec(
        _ url: URL,
        step: ApplyStep,
        args: [String],
        completed: inout [ApplyStep]
    ) async throws {
        let result: CommandResult
        do {
            result = try await runner.run(url.path, args: args)
        } catch {
            throw SwitchError.applyFailed(
                failedStep: step,
                completedSteps: completed,
                stderr: String(describing: error)
            )
        }
        guard result.exitCode == 0 else {
            throw SwitchError.applyFailed(
                failedStep: step,
                completedSteps: completed,
                stderr: result.stderr
            )
        }
        completed.append(step)
    }
}
