import Foundation

final class StateStore {
    private let fileURL: URL
    private let appsCacheURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(supportURL: URL = StateStore.defaultSupportURL()) {
        self.fileURL = supportURL.appendingPathComponent("state.json")
        self.appsCacheURL = supportURL.appendingPathComponent("apps-cache.json")
        self.encoder = JSONEncoder()
        self.decoder = JSONDecoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
    }

    private static func defaultSupportURL() -> URL {
        FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0]
        .appendingPathComponent("LaunchGrid", isDirectory: true)
    }

    func load() -> LaunchGridState {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return .empty
        }

        do {
            let data = try Data(contentsOf: fileURL)
            return try decoder.decode(LaunchGridState.self, from: data)
        } catch {
            NSLog("LaunchGrid failed to load state: \(error.localizedDescription)")
            return .empty
        }
    }

    func save(_ state: LaunchGridState) {
        do {
            let directoryURL = fileURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(
                at: directoryURL,
                withIntermediateDirectories: true
            )
            let data = try encoder.encode(state)
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            NSLog("LaunchGrid failed to save state: \(error.localizedDescription)")
        }
    }

    func loadCachedApps() -> [AppInfo] {
        guard FileManager.default.fileExists(atPath: appsCacheURL.path) else {
            return []
        }

        do {
            let data = try Data(contentsOf: appsCacheURL)
            return try decoder.decode([AppInfo].self, from: data)
        } catch {
            NSLog("LaunchGrid failed to load app cache: \(error.localizedDescription)")
            return []
        }
    }

    func saveCachedApps(_ apps: [AppInfo]) {
        guard !apps.isEmpty else {
            return
        }

        do {
            let directoryURL = appsCacheURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(
                at: directoryURL,
                withIntermediateDirectories: true
            )
            let data = try encoder.encode(apps)
            try data.write(to: appsCacheURL, options: [.atomic])
        } catch {
            NSLog("LaunchGrid failed to save app cache: \(error.localizedDescription)")
        }
    }
}
