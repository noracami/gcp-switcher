import Foundation

struct RealCommandRunner: CommandRunner {
    func run(_ executable: String, args: [String]) async throws -> CommandResult {
        let tempDir = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        let token = UUID().uuidString
        let stdoutURL = tempDir.appendingPathComponent("gcps_\(token).out")
        let stderrURL = tempDir.appendingPathComponent("gcps_\(token).err")
        FileManager.default.createFile(atPath: stdoutURL.path, contents: nil)
        FileManager.default.createFile(atPath: stderrURL.path, contents: nil)

        guard let stdoutWrite = FileHandle(forWritingAtPath: stdoutURL.path),
              let stderrWrite = FileHandle(forWritingAtPath: stderrURL.path) else {
            try? FileManager.default.removeItem(at: stdoutURL)
            try? FileManager.default.removeItem(at: stderrURL)
            throw CommandError.launchFailed(reason: "Could not open temp output files")
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = args
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = stdoutWrite
        process.standardError = stderrWrite

        return try await withCheckedThrowingContinuation { (cont: CheckedContinuation<CommandResult, Error>) in
            process.terminationHandler = { proc in
                try? stdoutWrite.close()
                try? stderrWrite.close()
                let outData = (try? Data(contentsOf: stdoutURL)) ?? Data()
                let errData = (try? Data(contentsOf: stderrURL)) ?? Data()
                try? FileManager.default.removeItem(at: stdoutURL)
                try? FileManager.default.removeItem(at: stderrURL)
                cont.resume(returning: CommandResult(
                    stdout: String(data: outData, encoding: .utf8) ?? "",
                    stderr: String(data: errData, encoding: .utf8) ?? "",
                    exitCode: proc.terminationStatus
                ))
            }

            do {
                try process.run()
            } catch {
                try? stdoutWrite.close()
                try? stderrWrite.close()
                try? FileManager.default.removeItem(at: stdoutURL)
                try? FileManager.default.removeItem(at: stderrURL)
                cont.resume(throwing: CommandError.launchFailed(reason: error.localizedDescription))
            }
        }
    }
}
