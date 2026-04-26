import Foundation

enum ServiceError: Error {
    case binaryNotFound(name: String)
    case commandFailed(stderr: String, exitCode: Int32)
    case parseFailed(reason: String)
}
