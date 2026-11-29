import Foundation

struct AppVersion: Codable, Equatable {
    let version: String
    let build: String
    let identifier: String

    static var current: AppVersion {
        AppVersion(info: Bundle.main.infoDictionary ?? [:])
    }

    init(info: [String: Any]) {
        version = info["CFBundleShortVersionString"] as? String ?? "Development"
        build = info["CFBundleVersion"] as? String ?? "local"
        identifier = info["CFBundleIdentifier"] as? String ?? "unbundled"
    }
}
