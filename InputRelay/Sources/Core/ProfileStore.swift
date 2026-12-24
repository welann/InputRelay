import Foundation

/// 配置文件与运行时激活状态分离。保留手动改过文件名的配置的实际路径。
final class ProfileStore {
    static let defaultDirectory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("InputRelay/Profiles")

    let directory: URL
    private var paths: [UUID: URL] = [:]
    private let files = FileManager.default
    private var emptyMarker: URL { directory.appendingPathComponent(".empty") }

    init(directory: URL = defaultDirectory) {
        self.directory = directory
    }

    func load() throws -> (profiles: [Profile], warnings: [String]) {
        try files.createDirectory(at: directory, withIntermediateDirectories: true)
        let urls = try files.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension.lowercased() == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        paths.removeAll()
        var profiles: [Profile] = []
        var warnings: [String] = []
        for url in urls {
            do {
                let profile = try JSONDecoder().decode(Profile.self, from: Data(contentsOf: url))
                guard paths[profile.id] == nil else {
                    warnings.append("\(url.lastPathComponent) 的配置 ID 重复，已跳过。")
                    continue
                }
                paths[profile.id] = url
                profiles.append(profile)
            } catch {
                warnings.append("无法读取 \(url.lastPathComponent)，已保留原文件。\(error.localizedDescription)")
            }
        }
        // 区分首次启动、用户主动清空和已有文件损坏三种情况。
        if urls.isEmpty && !files.fileExists(atPath: emptyMarker.path) {
            for profile in DefaultProfiles.make() {
                do {
                    try save(profile)
                    profiles.append(profile)
                } catch {
                    warnings.append("无法创建「\(profile.name)」。\(error.localizedDescription)")
                }
            }
        }
        return (profiles, warnings)
    }

    func save(_ profile: Profile) throws {
        let url = paths[profile.id] ?? directory.appendingPathComponent("\(profile.id.uuidString).json")
        let data = try JSONEncoder().encode(profile)
        try data.write(to: url, options: .atomic)
        paths[profile.id] = url
    }

    func delete(_ profile: Profile) throws {
        guard let url = paths[profile.id] else { throw CocoaError(.fileNoSuchFile) }
        if paths.count == 1 {
            try Data().write(to: emptyMarker, options: .atomic)
        }
        try files.removeItem(at: url)
        paths[profile.id] = nil
    }
}
