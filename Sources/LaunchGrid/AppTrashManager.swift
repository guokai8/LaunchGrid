import Foundation

struct AppTrashManager {
    func moveToTrash(_ app: AppInfo, includingRelatedItems relatedItems: [URL] = [], resolveAliasApp: Bool = false) throws {
        for url in relatedItems {
            if FileManager.default.fileExists(atPath: url.path) {
                var resultingURL: NSURL?
                try FileManager.default.trashItem(at: url, resultingItemURL: &resultingURL)
            }
        }

        let url = URL(fileURLWithPath: resolveAliasApp ? app.launchPath : app.path)
        var resultingURL: NSURL?
        try FileManager.default.trashItem(at: url, resultingItemURL: &resultingURL)
    }

    func relatedItems(for app: AppInfo) -> [URL] {
        guard let bundleIdentifier = app.bundleIdentifier, !bundleIdentifier.isEmpty else {
            return []
        }

        let home = FileManager.default.homeDirectoryForCurrentUser
        let library = home.appendingPathComponent("Library", isDirectory: true)
        let candidates = [
            library.appendingPathComponent("Application Support", isDirectory: true).appendingPathComponent(bundleIdentifier),
            library.appendingPathComponent("Caches", isDirectory: true).appendingPathComponent(bundleIdentifier),
            library.appendingPathComponent("Containers", isDirectory: true).appendingPathComponent(bundleIdentifier),
            library.appendingPathComponent("HTTPStorages", isDirectory: true).appendingPathComponent(bundleIdentifier),
            library.appendingPathComponent("Logs", isDirectory: true).appendingPathComponent(bundleIdentifier),
            library.appendingPathComponent("Preferences", isDirectory: true).appendingPathComponent("\(bundleIdentifier).plist"),
            library.appendingPathComponent("Saved Application State", isDirectory: true).appendingPathComponent("\(bundleIdentifier).savedState"),
            library.appendingPathComponent("WebKit", isDirectory: true).appendingPathComponent(bundleIdentifier)
        ]

        return candidates.filter { url in
            FileManager.default.fileExists(atPath: url.path)
        }
    }
}
