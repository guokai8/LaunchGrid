import Foundation

struct LaunchOSImportedLayout {
    var orderedIDs: [String]
    var folders: [LaunchFolder]
    var hiddenIDs: Set<String>
    var customNames: [String: String]
}

struct LaunchOSLayoutImporter {
    func importLayout(knownApps: [AppInfo]) throws -> LaunchOSImportedLayout {
        let databaseURL = try launchOSDatabaseURL()
        let groups = try readGroups(from: databaseURL)
        let apps = try readApps(from: databaseURL, knownApps: knownApps)
        let appsByGroup = Dictionary(grouping: apps, by: \.groupPrimaryKey)

        var emitted = Set<String>()
        var orderedIDs: [String] = []
        var folders: [LaunchFolder] = []

        for group in groups {
            let groupApps = (appsByGroup[group.primaryKey] ?? [])
                .compactMap(\.resolvedID)
                .filter { emitted.insert($0).inserted }

            guard !groupApps.isEmpty else {
                continue
            }

            if group.isFolder {
                let folder = LaunchFolder(
                    id: "folder:launchos:\(group.stableID)",
                    name: group.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Folder" : group.name,
                    appIDs: groupApps
                )
                folders.append(folder)
                orderedIDs.append(folder.id)
            } else {
                orderedIDs.append(contentsOf: groupApps)
            }
        }

        let remainingIDs = knownApps.map(\.id).filter { emitted.insert($0).inserted }
        orderedIDs.append(contentsOf: remainingIDs)

        var customNames: [String: String] = [:]
        for app in apps {
            guard let resolvedID = app.resolvedID,
                  let alias = app.alias?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !alias.isEmpty else {
                continue
            }
            customNames[resolvedID] = alias
        }

        return LaunchOSImportedLayout(
            orderedIDs: orderedIDs,
            folders: folders,
            hiddenIDs: Set(apps.filter(\.isHidden).compactMap(\.resolvedID)),
            customNames: customNames
        )
    }

    private func launchOSDatabaseURL() throws -> URL {
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Application Support", isDirectory: true)
            .appendingPathComponent("LaunchOS", isDirectory: true)
            .appendingPathComponent("LaunchOS.sqlite")

        guard FileManager.default.fileExists(atPath: url.path) else {
            throw LaunchOSImportError.databaseNotFound(url.path)
        }
        return url
    }

    private func readGroups(from databaseURL: URL) throws -> [LaunchOSGroupRow] {
        let query = """
        SELECT Z_PK,
               COALESCE(ZID, ''),
               COALESCE(ZISFOLDER, 0),
               COALESCE(ZORDER, 0),
               COALESCE(ZPAGE, 0),
               COALESCE(ZNAME, '')
        FROM ZGROUPENTITY
        ORDER BY COALESCE(ZPAGE, 0), COALESCE(ZORDER, 0), Z_PK;
        """

        return try runSQLite(query: query, databaseURL: databaseURL).compactMap { line in
            let fields = line.components(separatedBy: "\t")
            guard fields.count >= 6,
                  let primaryKey = Int(fields[0]) else {
                return nil
            }
            return LaunchOSGroupRow(
                primaryKey: primaryKey,
                sourceID: fields[1],
                isFolder: fields[2] == "1",
                name: fields[5]
            )
        }
    }

    private func readApps(from databaseURL: URL, knownApps: [AppInfo]) throws -> [LaunchOSAppRow] {
        let query = """
        SELECT COALESCE(ZGROUP, 0),
               COALESCE(ZORDER, 0),
               COALESCE(ZHIDDEN, 0),
               COALESCE(ZBUNDLEID, ''),
               COALESCE(ZURL, ''),
               COALESCE(ZALIAS, ''),
               COALESCE(ZNAME, '')
        FROM ZAPPENTITY
        ORDER BY COALESCE(ZGROUP, 0), COALESCE(ZORDER, 0), Z_PK;
        """

        let knownIDs = Set(knownApps.map(\.id))
        var pathMap: [String: String] = [:]
        for app in knownApps {
            pathMap[URL(fileURLWithPath: app.launchPath).standardizedFileURL.path] = app.id
        }

        return try runSQLite(query: query, databaseURL: databaseURL).compactMap { line in
            let fields = line.components(separatedBy: "\t")
            guard fields.count >= 7,
                  let groupPrimaryKey = Int(fields[0]) else {
                return nil
            }

            let bundleID = fields[3]
            let resolvedID: String?
            if knownIDs.contains(bundleID) {
                resolvedID = bundleID
            } else {
                resolvedID = resolveID(fromLaunchOSURL: fields[4], pathMap: pathMap)
            }

            return LaunchOSAppRow(
                groupPrimaryKey: groupPrimaryKey,
                isHidden: fields[2] == "1",
                bundleID: bundleID,
                sourceURL: fields[4],
                alias: fields[5],
                name: fields[6],
                resolvedID: resolvedID
            )
        }
    }

    private func runSQLite(query: String, databaseURL: URL) throws -> [String] {
        let process = Process()
        let output = Pipe()
        let errorOutput = Pipe()

        process.executableURL = URL(fileURLWithPath: "/usr/bin/sqlite3")
        process.arguments = ["-readonly", "-separator", "\t", databaseURL.path, query]
        process.standardOutput = output
        process.standardError = errorOutput

        try process.run()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            let data = errorOutput.fileHandleForReading.readDataToEndOfFile()
            let message = String(data: data, encoding: .utf8) ?? "sqlite3 failed"
            throw LaunchOSImportError.sqliteFailed(message)
        }

        let data = output.fileHandleForReading.readDataToEndOfFile()
        guard let text = String(data: data, encoding: .utf8) else {
            throw LaunchOSImportError.invalidOutput
        }

        return text
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map(String.init)
    }

    private func resolveID(fromLaunchOSURL value: String, pathMap: [String: String]) -> String? {
        guard let url = URL(string: value), url.isFileURL else {
            return nil
        }
        return pathMap[url.standardizedFileURL.path]
    }
}

private struct LaunchOSGroupRow {
    let primaryKey: Int
    let sourceID: String
    let isFolder: Bool
    let name: String

    var stableID: String {
        sourceID.isEmpty ? String(primaryKey) : sourceID
    }
}

private struct LaunchOSAppRow {
    let groupPrimaryKey: Int
    let isHidden: Bool
    let bundleID: String
    let sourceURL: String
    let alias: String?
    let name: String
    let resolvedID: String?
}

enum LaunchOSImportError: LocalizedError {
    case databaseNotFound(String)
    case sqliteFailed(String)
    case invalidOutput

    var errorDescription: String? {
        switch self {
        case .databaseNotFound(let path):
            return "LaunchOS database was not found at \(path)."
        case .sqliteFailed(let message):
            return "sqlite3 could not read the LaunchOS database: \(message)"
        case .invalidOutput:
            return "LaunchOS database output could not be decoded."
        }
    }
}
