import Foundation

struct RealCommandRunner: CommandRunner {
    func run(_ executable: String, args: [String]) async throws -> CommandResult {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = args
        process.standardInput = FileHandle.nullDevice

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        do {
            try process.run()
        } catch {
            throw CommandError.launchFailed(reason: error.localizedDescription)
        }

        async let outData: Data = readToEnd(stdoutPipe.fileHandleForReading)
        async let errData: Data = readToEnd(stderrPipe.fileHandleForReading)
        let (out, err) = await (outData, errData)

        await Task.detached(priority: .userInitiated) {
            process.waitUntilExit()
        }.value

        return CommandResult(
            stdout: String(data: out, encoding: .utf8) ?? "",
            stderr: String(data: err, encoding: .utf8) ?? "",
            exitCode: process.terminationStatus
        )
    }

    private func readToEnd(_ handle: FileHandle) async -> Data {
        await Task.detached(priority: .userInitiated) {
            (try? handle.readToEnd()) ?? Data()
        }.value
    }
}
