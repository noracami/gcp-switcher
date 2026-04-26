import Foundation

struct Profile: Codable, Identifiable, Hashable {
    let id: String
    var name: String
    var color: String
    var emoji: String
    var gcloud: GcloudSettings
    var kubernetes: KubernetesSettings?
    var createdAt: Date
    var updatedAt: Date
}

struct GcloudSettings: Codable, Hashable {
    var configuration: String
    var project: String?
    var region: String?
    var zone: String?
}

struct KubernetesSettings: Codable, Hashable {
    var context: String
    var autoFetchCredentials: Bool
}

struct ProfileFile: Codable {
    var version: Int
    var profiles: [Profile]
}
