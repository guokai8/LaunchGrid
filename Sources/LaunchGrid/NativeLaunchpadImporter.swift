import Foundation

struct NativeLaunchpadImporter {
    func orderedBundleIdentifiers() throws -> [String] {
        let databaseURL = try launchpadDatabaseURL()
        let query = """
        SELECT apps.bundleid
        FROM apps
        JOIN items ON apps.item_id = items.ROWID
        WHERE apps.bundleid IS NOT NULL AND apps.bundleid != ''
        ORDER BY items.parent_id, items.ordering;
        """

        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/sqlite3")
        process.arguments = [databaseURL.path, query]
        process.standardOutput = output
        process.standardError = Pipe()

        try process.run()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            throw ImportError.sqliteFailed
        }

        let data = output.fileHandleForReading.readDataToEndOfFile()
        guard let text = String(data: data, encoding: .utf8) else {
            throw ImportError.invalidOutput
        }

        return text
            .split(separator: "\n")
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private func launchpadDatabaseURL() throws -> URL {
        let temporaryDirectory = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        let varFolder = temporaryDirectory.deletingLastPathComponent()
        let databaseURL = varFolder
            .appendingPathComponent("0", isDirectory: true)
            .appendingPathComponent("com.apple.dock.launchpad", isDirectory: true)
            .appendingPathComponent("db", isDirectory: true)
            .appendingPathComponent("db")

        guard FileManager.default.fileExists(atPath: databaseURL.path) else {
            throw ImportError.databaseNotFound(databaseURL.path)
        }

        return databaseURL
    }
}

enum ImportError: LocalizedError {
    case databaseNotFound(String)
    case sqliteFailed
    case invalidOutput

    var errorDescription: String? {
        switch self {
        case .databaseNotFound(let path):
            return "Native Launchpad database was not found at \(path)."
        case .sqliteFailed:
            return "sqlite3 could not read the native Launchpad database."
        case .invalidOutput:
            return "Native Launchpad database output could not be decoded."
        }
    }
}
