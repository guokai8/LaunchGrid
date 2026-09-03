import AppKit
import Foundation

struct AppInfo: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var customName: String?
    var bundleIdentifier: String?
    var path: String
    var resolvedPath: String?
    var category: String?
    var order: Int
    var isHidden: Bool
    var isAlias: Bool
    var lastLaunchedAt: Date?
    var addedAt: Date?
    var installDate: Date?
    var contentModificationDate: Date?

    init(
        id: String,
        name: String,
        customName: String?,
        bundleIdentifier: String?,
        path: String,
        resolvedPath: String? = nil,
        category: String?,
        order: Int,
        isHidden: Bool,
        isAlias: Bool = false,
        lastLaunchedAt: Date?,
        addedAt: Date? = nil,
        installDate: Date? = nil,
        contentModificationDate: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.customName = customName
        self.bundleIdentifier = bundleIdentifier
        self.path = path
        self.resolvedPath = resolvedPath
        self.category = category
        self.order = order
        self.isHidden = isHidden
        self.isAlias = isAlias
        self.lastLaunchedAt = lastLaunchedAt
        self.addedAt = addedAt
        self.installDate = installDate
        self.contentModificationDate = contentModificationDate
    }

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case customName
        case bundleIdentifier
        case path
        case resolvedPath
        case category
        case order
        case isHidden
        case isAlias
        case lastLaunchedAt
        case addedAt
        case installDate
        case contentModificationDate
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(String.self, forKey: .id)
        self.name = try container.decode(String.self, forKey: .name)
        self.customName = try container.decodeIfPresent(String.self, forKey: .customName)
        self.bundleIdentifier = try container.decodeIfPresent(String.self, forKey: .bundleIdentifier)
        self.path = try container.decode(String.self, forKey: .path)
        self.resolvedPath = try container.decodeIfPresent(String.self, forKey: .resolvedPath)
        self.category = try container.decodeIfPresent(String.self, forKey: .category)
        self.order = try container.decodeIfPresent(Int.self, forKey: .order) ?? 0
        self.isHidden = try container.decodeIfPresent(Bool.self, forKey: .isHidden) ?? false
        self.isAlias = try container.decodeIfPresent(Bool.self, forKey: .isAlias) ?? false
        self.lastLaunchedAt = try container.decodeIfPresent(Date.self, forKey: .lastLaunchedAt)
        self.addedAt = try container.decodeIfPresent(Date.self, forKey: .addedAt)
        self.installDate = try container.decodeIfPresent(Date.self, forKey: .installDate)
        self.contentModificationDate = try container.decodeIfPresent(Date.self, forKey: .contentModificationDate)
    }

    var displayName: String {
        let trimmed = customName?.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed?.isEmpty == false ? trimmed! : name
    }

    var launchPath: String {
        resolvedPath?.isEmpty == false ? resolvedPath! : path
    }

    var searchableText: String {
        [
            name,
            customName ?? "",
            bundleIdentifier ?? "",
            category ?? "",
            path,
            resolvedPath ?? ""
        ]
        .joined(separator: " ")
        .localizedLowercase
    }
}

extension AppInfo {
    static func stableID(bundleIdentifier: String?, path: String) -> String {
        if let bundleIdentifier, !bundleIdentifier.isEmpty {
            return bundleIdentifier
        }
        return path
    }
}
