import Foundation

struct LaunchFolder: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var appIDs: [String]

    static func make(name: String, appIDs: [String]) -> LaunchFolder {
        LaunchFolder(
            id: "folder:\(UUID().uuidString)",
            name: name,
            appIDs: distinctPreservingOrder(appIDs)
        )
    }

    private static func distinctPreservingOrder(_ values: [String]) -> [String] {
        var seen = Set<String>()
        return values.filter { seen.insert($0).inserted }
    }
}

enum LauncherDisplayItem: Identifiable, Hashable {
    case app(AppInfo)
    case folder(LaunchFolder, [AppInfo])

    var id: String {
        switch self {
        case .app(let app):
            return app.id
        case .folder(let folder, _):
            return folder.id
        }
    }

    var title: String {
        switch self {
        case .app(let app):
            return app.displayName
        case .folder(let folder, _):
            return folder.name
        }
    }

    var appIDs: [String] {
        switch self {
        case .app(let app):
            return [app.id]
        case .folder(_, let apps):
            return apps.map(\.id)
        }
    }

    var folderID: String? {
        switch self {
        case .app:
            return nil
        case .folder(let folder, _):
            return folder.id
        }
    }

    var representativeApp: AppInfo? {
        switch self {
        case .app(let app):
            return app
        case .folder(_, let apps):
            return apps.first
        }
    }
}
