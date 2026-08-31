import Foundation

struct LaunchGridState: Codable {
    var hiddenIDs: Set<String>
    var orderedIDs: [String]
    var lastLaunchDates: [String: Date]
    var appAddedDates: [String: Date]
    var customNames: [String: String]
    var customSourcePaths: [String]
    var customAppPaths: [String]
    var gridColumns: Int
    var gridRows: Int
    var usesVerticalScroll: Bool
    var launchesFullScreen: Bool
    var backgroundStyle: LauncherBackgroundStyle
    var backgroundTintOpacity: Double
    var backgroundBlurStrength: Double
    var iconStyle: LauncherIconStyle
    var colorSchemePreference: LauncherColorSchemePreference
    var hotCornerEnabled: Bool
    var hotCorner: HotCorner
    var hotCornerCloseEnabled: Bool
    var hotCornerClose: HotCorner
    var hotCornerTriggerDelay: Double
    var displayPolicy: LauncherDisplayPolicy
    var pinnedDisplayID: UInt32?
    var lastUsedDisplayID: UInt32?
    var interactionModelVersion: Int
    var hideNames: Bool
    var showHiddenAppsInSearch: Bool
    var showDockIcon: Bool
    var showMenuBarIcon: Bool
    var hideSystemDock: Bool
    var returnToFirstPageOnOpen: Bool
    var enableF4Shortcut: Bool
    var enableCommandOptionSpaceShortcut: Bool
    var enableTrackpadGesture: Bool
    var trackpadGestureSensitivity: Double
    var enableOptionUninstallMode: Bool
    var sortMethod: LayoutSortMethod
    var sortDirection: LayoutSortDirection
    var folders: [LaunchFolder]
    var folderPlacement: FolderPlacement
    var sortsFolderContents: Bool
    var autoRefreshIcons: Bool

    static let currentInteractionModelVersion = 5

    static let empty = LaunchGridState(
        hiddenIDs: [],
        orderedIDs: [],
        lastLaunchDates: [:],
        appAddedDates: [:],
        customNames: [:],
        customSourcePaths: [],
        customAppPaths: [],
        gridColumns: 7,
        gridRows: 5,
        usesVerticalScroll: false,
        launchesFullScreen: false,
        backgroundStyle: .liquidGlass,
        backgroundTintOpacity: 0.18,
        backgroundBlurStrength: 0.74,
        iconStyle: .colorTiles,
        colorSchemePreference: .system,
        hotCornerEnabled: false,
        hotCorner: .topLeft,
        hotCornerCloseEnabled: false,
        hotCornerClose: .bottomLeft,
        hotCornerTriggerDelay: 0.04,
        displayPolicy: .followsMouse,
        pinnedDisplayID: nil,
        lastUsedDisplayID: nil,
        interactionModelVersion: LaunchGridState.currentInteractionModelVersion,
        hideNames: false,
        showHiddenAppsInSearch: false,
        showDockIcon: false,
        showMenuBarIcon: true,
        hideSystemDock: false,
        returnToFirstPageOnOpen: false,
        enableF4Shortcut: true,
        enableCommandOptionSpaceShortcut: true,
        enableTrackpadGesture: true,
        trackpadGestureSensitivity: 0.34,
        enableOptionUninstallMode: true,
        sortMethod: .name,
        sortDirection: .ascending,
        folders: [],
        folderPlacement: .beforeApps,
        sortsFolderContents: false,
        autoRefreshIcons: true
    )

    init(
        hiddenIDs: Set<String>,
        orderedIDs: [String],
        lastLaunchDates: [String: Date],
        appAddedDates: [String: Date],
        customNames: [String: String],
        customSourcePaths: [String],
        customAppPaths: [String],
        gridColumns: Int,
        gridRows: Int,
        usesVerticalScroll: Bool,
        launchesFullScreen: Bool,
        backgroundStyle: LauncherBackgroundStyle,
        backgroundTintOpacity: Double,
        backgroundBlurStrength: Double,
        iconStyle: LauncherIconStyle,
        colorSchemePreference: LauncherColorSchemePreference,
        hotCornerEnabled: Bool,
        hotCorner: HotCorner,
        hotCornerCloseEnabled: Bool,
        hotCornerClose: HotCorner,
        hotCornerTriggerDelay: Double,
        displayPolicy: LauncherDisplayPolicy,
        pinnedDisplayID: UInt32?,
        lastUsedDisplayID: UInt32?,
        interactionModelVersion: Int,
        hideNames: Bool,
        showHiddenAppsInSearch: Bool,
        showDockIcon: Bool,
        showMenuBarIcon: Bool,
        hideSystemDock: Bool,
        returnToFirstPageOnOpen: Bool,
        enableF4Shortcut: Bool,
        enableCommandOptionSpaceShortcut: Bool,
        enableTrackpadGesture: Bool,
        trackpadGestureSensitivity: Double,
        enableOptionUninstallMode: Bool,
        sortMethod: LayoutSortMethod,
        sortDirection: LayoutSortDirection,
        folders: [LaunchFolder],
        folderPlacement: FolderPlacement,
        sortsFolderContents: Bool,
        autoRefreshIcons: Bool
    ) {
        self.hiddenIDs = hiddenIDs
        self.orderedIDs = orderedIDs
        self.lastLaunchDates = lastLaunchDates
        self.appAddedDates = appAddedDates
        self.customNames = customNames
        self.customSourcePaths = customSourcePaths
        self.customAppPaths = customAppPaths
        self.gridColumns = gridColumns
        self.gridRows = gridRows
        self.usesVerticalScroll = usesVerticalScroll
        self.launchesFullScreen = launchesFullScreen
        self.backgroundStyle = backgroundStyle
        self.backgroundTintOpacity = backgroundTintOpacity
        self.backgroundBlurStrength = backgroundBlurStrength
        self.iconStyle = iconStyle
        self.colorSchemePreference = colorSchemePreference
        self.hotCornerEnabled = hotCornerEnabled
        self.hotCorner = hotCorner
        self.hotCornerCloseEnabled = hotCornerCloseEnabled
        self.hotCornerClose = hotCornerClose
        self.hotCornerTriggerDelay = hotCornerTriggerDelay
        self.displayPolicy = displayPolicy
        self.pinnedDisplayID = pinnedDisplayID
        self.lastUsedDisplayID = lastUsedDisplayID
        self.interactionModelVersion = interactionModelVersion
        self.hideNames = hideNames
        self.showHiddenAppsInSearch = showHiddenAppsInSearch
        self.showDockIcon = showDockIcon
        self.showMenuBarIcon = showMenuBarIcon
        self.hideSystemDock = hideSystemDock
        self.returnToFirstPageOnOpen = returnToFirstPageOnOpen
        self.enableF4Shortcut = enableF4Shortcut
        self.enableCommandOptionSpaceShortcut = enableCommandOptionSpaceShortcut
        self.enableTrackpadGesture = enableTrackpadGesture
        self.trackpadGestureSensitivity = trackpadGestureSensitivity
        self.enableOptionUninstallMode = enableOptionUninstallMode
        self.sortMethod = sortMethod
        self.sortDirection = sortDirection
        self.folders = folders
        self.folderPlacement = folderPlacement
        self.sortsFolderContents = sortsFolderContents
        self.autoRefreshIcons = autoRefreshIcons
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.hiddenIDs = try container.decodeIfPresent(Set<String>.self, forKey: .hiddenIDs) ?? []
        self.orderedIDs = try container.decodeIfPresent([String].self, forKey: .orderedIDs) ?? []
        self.lastLaunchDates = try container.decodeIfPresent([String: Date].self, forKey: .lastLaunchDates) ?? [:]
        self.appAddedDates = try container.decodeIfPresent([String: Date].self, forKey: .appAddedDates) ?? [:]
        self.customNames = try container.decodeIfPresent([String: String].self, forKey: .customNames) ?? [:]
        self.customSourcePaths = try container.decodeIfPresent([String].self, forKey: .customSourcePaths) ?? []
        self.customAppPaths = try container.decodeIfPresent([String].self, forKey: .customAppPaths) ?? []
        self.gridColumns = try container.decodeIfPresent(Int.self, forKey: .gridColumns) ?? 7
        self.gridRows = try container.decodeIfPresent(Int.self, forKey: .gridRows) ?? 5
        self.usesVerticalScroll = try container.decodeIfPresent(Bool.self, forKey: .usesVerticalScroll) ?? false
        self.launchesFullScreen = try container.decodeIfPresent(Bool.self, forKey: .launchesFullScreen) ?? false
        self.backgroundStyle = try container.decodeIfPresent(LauncherBackgroundStyle.self, forKey: .backgroundStyle) ?? .liquidGlass
        self.backgroundTintOpacity = try container.decodeIfPresent(Double.self, forKey: .backgroundTintOpacity) ?? 0.18
        self.backgroundBlurStrength = try container.decodeIfPresent(Double.self, forKey: .backgroundBlurStrength) ?? 0.74
        self.iconStyle = try container.decodeIfPresent(LauncherIconStyle.self, forKey: .iconStyle) ?? .colorTiles
        self.colorSchemePreference = try container.decodeIfPresent(LauncherColorSchemePreference.self, forKey: .colorSchemePreference) ?? .system
        self.hotCornerEnabled = try container.decodeIfPresent(Bool.self, forKey: .hotCornerEnabled) ?? false
        self.hotCorner = try container.decodeIfPresent(HotCorner.self, forKey: .hotCorner) ?? .topLeft
        self.hotCornerCloseEnabled = try container.decodeIfPresent(Bool.self, forKey: .hotCornerCloseEnabled) ?? false
        self.hotCornerClose = try container.decodeIfPresent(HotCorner.self, forKey: .hotCornerClose) ?? .bottomLeft
        self.hotCornerTriggerDelay = try container.decodeIfPresent(Double.self, forKey: .hotCornerTriggerDelay) ?? 0.04
        self.displayPolicy = try container.decodeIfPresent(LauncherDisplayPolicy.self, forKey: .displayPolicy) ?? .followsMouse
        self.pinnedDisplayID = try container.decodeIfPresent(UInt32.self, forKey: .pinnedDisplayID)
        self.lastUsedDisplayID = try container.decodeIfPresent(UInt32.self, forKey: .lastUsedDisplayID)
        self.interactionModelVersion = try container.decodeIfPresent(Int.self, forKey: .interactionModelVersion) ?? 0
        self.hideNames = try container.decodeIfPresent(Bool.self, forKey: .hideNames) ?? false
        self.showHiddenAppsInSearch = try container.decodeIfPresent(Bool.self, forKey: .showHiddenAppsInSearch) ?? false
        self.showDockIcon = try container.decodeIfPresent(Bool.self, forKey: .showDockIcon) ?? false
        self.showMenuBarIcon = try container.decodeIfPresent(Bool.self, forKey: .showMenuBarIcon) ?? true
        self.hideSystemDock = try container.decodeIfPresent(Bool.self, forKey: .hideSystemDock) ?? false
        self.returnToFirstPageOnOpen = try container.decodeIfPresent(Bool.self, forKey: .returnToFirstPageOnOpen) ?? false
        self.enableF4Shortcut = try container.decodeIfPresent(Bool.self, forKey: .enableF4Shortcut) ?? true
        self.enableCommandOptionSpaceShortcut = try container.decodeIfPresent(Bool.self, forKey: .enableCommandOptionSpaceShortcut) ?? true
        self.enableTrackpadGesture = try container.decodeIfPresent(Bool.self, forKey: .enableTrackpadGesture) ?? true
        self.trackpadGestureSensitivity = try container.decodeIfPresent(Double.self, forKey: .trackpadGestureSensitivity) ?? 0.34
        self.enableOptionUninstallMode = try container.decodeIfPresent(Bool.self, forKey: .enableOptionUninstallMode) ?? true
        self.sortMethod = try container.decodeIfPresent(LayoutSortMethod.self, forKey: .sortMethod) ?? .name
        self.sortDirection = try container.decodeIfPresent(LayoutSortDirection.self, forKey: .sortDirection) ?? .ascending
        self.folders = try container.decodeIfPresent([LaunchFolder].self, forKey: .folders) ?? []
        self.folderPlacement = try container.decodeIfPresent(FolderPlacement.self, forKey: .folderPlacement) ?? .beforeApps
        self.sortsFolderContents = try container.decodeIfPresent(Bool.self, forKey: .sortsFolderContents) ?? false
        self.autoRefreshIcons = try container.decodeIfPresent(Bool.self, forKey: .autoRefreshIcons) ?? true
    }

    mutating func migrateForCurrentVersion() -> Bool {
        var didChange = false

        if launchesFullScreen {
            launchesFullScreen = false
            didChange = true
        }

        let clampedRows = min(max(gridRows, 3), 6)
        if clampedRows != gridRows {
            gridRows = clampedRows
            didChange = true
        }

        let clampedColumns = min(max(gridColumns, 5), 10)
        if clampedColumns != gridColumns {
            gridColumns = clampedColumns
            didChange = true
        }

        let clampedOpacity = min(max(backgroundTintOpacity, 0), 0.45)
        if clampedOpacity != backgroundTintOpacity {
            backgroundTintOpacity = clampedOpacity
            didChange = true
        }

        let clampedBlur = min(max(backgroundBlurStrength, 0.30), 1.00)
        if clampedBlur != backgroundBlurStrength {
            backgroundBlurStrength = clampedBlur
            didChange = true
        }

        let clampedHotCornerDelay = min(max(hotCornerTriggerDelay, 0.0), 1.20)
        if clampedHotCornerDelay != hotCornerTriggerDelay {
            hotCornerTriggerDelay = clampedHotCornerDelay
            didChange = true
        }

        let clampedSensitivity = min(max(trackpadGestureSensitivity, 0.18), 0.70)
        if clampedSensitivity != trackpadGestureSensitivity {
            trackpadGestureSensitivity = clampedSensitivity
            didChange = true
        }

        if interactionModelVersion < 2 {
            usesVerticalScroll = false
            if gridRows == 4 {
                gridRows = 5
            }
            didChange = true
        }

        if interactionModelVersion < 4, iconStyle == .native {
            iconStyle = .colorTiles
            didChange = true
        }

        if interactionModelVersion < Self.currentInteractionModelVersion {
            interactionModelVersion = Self.currentInteractionModelVersion
            didChange = true
        }

        if !showDockIcon && !showMenuBarIcon {
            showMenuBarIcon = true
            didChange = true
        }

        let normalizedFolders = folders
            .filter { !$0.appIDs.isEmpty }
            .map { folder in
                var updated = folder
                var seen = Set<String>()
                updated.appIDs = folder.appIDs.filter { seen.insert($0).inserted }
                return updated
            }

        if normalizedFolders != folders {
            folders = normalizedFolders
            didChange = true
        }

        return didChange
    }
}

enum HotCorner: String, CaseIterable, Codable, Identifiable {
    case topLeft
    case topRight
    case bottomLeft
    case bottomRight

    var id: String {
        rawValue
    }

    var title: String {
        switch self {
        case .topLeft:
            return "Top Left"
        case .topRight:
            return "Top Right"
        case .bottomLeft:
            return "Bottom Left"
        case .bottomRight:
            return "Bottom Right"
        }
    }
}

enum LauncherBackgroundStyle: String, CaseIterable, Codable, Identifiable {
    case liquidGlass
    case darkGlass
    case clear

    var id: String {
        rawValue
    }

    var title: String {
        switch self {
        case .liquidGlass:
            return "Liquid Glass"
        case .darkGlass:
            return "Dark Glass"
        case .clear:
            return "Clear"
        }
    }
}

enum LauncherIconStyle: String, CaseIterable, Codable, Identifiable {
    case native
    case glassTiles
    case colorTiles
    case compact

    var id: String {
        rawValue
    }

    var title: String {
        switch self {
        case .native:
            return "Native"
        case .glassTiles:
            return "Glass Tiles"
        case .colorTiles:
            return "Color Tiles"
        case .compact:
            return "Compact"
        }
    }
}

enum LauncherColorSchemePreference: String, CaseIterable, Codable, Identifiable {
    case system
    case light
    case dark

    var id: String {
        rawValue
    }

    var title: String {
        switch self {
        case .system:
            return "System"
        case .light:
            return "Light"
        case .dark:
            return "Dark"
        }
    }
}

enum LauncherDisplayPolicy: String, CaseIterable, Codable, Identifiable {
    case followsMouse
    case activeScreen
    case lastUsedScreen
    case pinnedDisplay
    case mainDisplay

    var id: String {
        rawValue
    }

    var title: String {
        switch self {
        case .followsMouse:
            return "Follows Mouse"
        case .activeScreen:
            return "Active Screen"
        case .lastUsedScreen:
            return "Last Used Screen"
        case .pinnedDisplay:
            return "Pinned Display"
        case .mainDisplay:
            return "Main Display"
        }
    }
}

enum LayoutSortMethod: String, CaseIterable, Codable, Identifiable {
    case name
    case category
    case recentlyLaunched
    case installedDate
    case addedDate
    case path

    var id: String {
        rawValue
    }

    var title: String {
        switch self {
        case .name:
            return "Name"
        case .category:
            return "Category"
        case .recentlyLaunched:
            return "Recent Launch"
        case .installedDate:
            return "Installed"
        case .addedDate:
            return "Added"
        case .path:
            return "Path"
        }
    }
}

enum LayoutSortDirection: String, CaseIterable, Codable, Identifiable {
    case ascending
    case descending

    var id: String {
        rawValue
    }

    var title: String {
        switch self {
        case .ascending:
            return "Ascending"
        case .descending:
            return "Descending"
        }
    }
}

enum FolderPlacement: String, CaseIterable, Codable, Identifiable {
    case beforeApps
    case afterApps
    case keepPosition

    var id: String {
        rawValue
    }

    var title: String {
        switch self {
        case .beforeApps:
            return "Before Apps"
        case .afterApps:
            return "After Apps"
        case .keepPosition:
            return "Keep Position"
        }
    }
}
