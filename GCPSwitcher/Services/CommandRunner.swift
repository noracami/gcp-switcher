import Foundation

protocol CommandRunner {
    func run(_ executable: String, args: [String]) async throws -> CommandResult
}

struct CommandResult {
    let stdout: String
    let stderr: String
    let exitCode: Int32
}

enum CommandError: Error {
    case nonZeroExit(code: Int32, stderr: String)
    case launchFailed(reason: String)
}
