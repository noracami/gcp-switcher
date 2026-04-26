import Foundation

enum ProfileStoreError: Error {
    case unsupportedVersion(found: Int, supported: Int)
}

final class ProfileStore {
    static let currentVersion = 1

    static let defaultFileURL: URL = {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return home
            .appendingPathComponent(".config", isDirectory: true)
            .appendingPathComponent("gcp-switcher", isDirectory: true)
            .appendingPathComponent("profiles.json")
    }()

    private let fileURL: URL

    init(fileURL: URL = ProfileStore.defaultFileURL) {
        self.fileURL = fileURL
    }

    func load() throws -> [Profile] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return []
        }
        let data = try Data(contentsOf: fileURL)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let file = try decoder.decode(ProfileFile.self, from: data)
        guard file.version == Self.currentVersion else {
            throw ProfileStoreError.unsupportedVersion(
                found: file.version,
                supported: Self.currentVersion
            )
        }
        return file.profiles
    }

    func save(_ profiles: [Profile]) throws {
        let file = ProfileFile(version: Self.currentVersion, profiles: profiles)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(file)

        let dir = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        try data.write(to: fileURL, options: [.atomic])
    }
}
