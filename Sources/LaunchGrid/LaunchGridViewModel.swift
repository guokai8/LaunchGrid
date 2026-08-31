import AppKit
import Foundation
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class LaunchGridViewModel: ObservableObject {
    @Published var apps: [AppInfo] = []
    @Published var searchText = ""
    @Published var isRefreshing = false
    @Published var statusMessage = "Ready"
    @Published var currentPage = 0
    @Published var openedFolderID: String?

    @Published private(set) var gridColumns: Int
    @Published private(set) var gridRows: Int
    @Published private(set) var usesVerticalScroll: Bool
    @Published private(set) var launchesFullScreen: Bool
    @Published private(set) var backgroundStyle: LauncherBackgroundStyle
    @Published private(set) var backgroundTintOpacity: Double
    @Published private(set) var backgroundBlurStrength: Double
    @Published private(set) var iconStyle: LauncherIconStyle
    @Published private(set) var colorSchemePreference: LauncherColorSchemePreference
    @Published private(set) var customSourcePaths: [String]
    @Published private(set) var customAppPaths: [String]
    @Published private(set) var hotCornerEnabled: Bool
    @Published private(set) var hotCorner: HotCorner
    @Published private(set) var hotCornerCloseEnabled: Bool
    @Published private(set) var hotCornerClose: HotCorner
    @Published private(set) var hotCornerTriggerDelay: Double
    @Published private(set) var displayPolicy: LauncherDisplayPolicy
    @Published private(set) var pinnedDisplayID: UInt32?
    @Published private(set) var lastUsedDisplayID: UInt32?
    @Published private(set) var hideNames: Bool
    @Published private(set) var showHiddenAppsInSearch: Bool
    @Published private(set) var showDockIcon: Bool
    @Published private(set) var showMenuBarIcon: Bool
    @Published private(set) var hideSystemDock: Bool
    @Published private(set) var returnToFirstPageOnOpen: Bool
    @Published private(set) var enableF4Shortcut: Bool
    @Published private(set) var enableCommandOptionSpaceShortcut: Bool
    @Published private(set) var enableTrackpadGesture: Bool
    @Published private(set) var trackpadGestureSensitivity: Double
    @Published private(set) var enableOptionUninstallMode: Bool
    @Published private(set) var sortMethod: LayoutSortMethod
    @Published private(set) var sortDirection: LayoutSortDirection
    @Published private(set) var folders: [LaunchFolder]
    @Published private(set) var folderPlacement: FolderPlacement
    @Published private(set) var sortsFolderContents: Bool
    @Published private(set) var autoRefreshIcons: Bool

    private let store = StateStore()
    private var state: LaunchGridState
    var systemIntegrationDidChange: (() -> Void)?
    var hotKeysDidChange: (() -> Void)?
    var gestureSettingsDidChange: (() -> Void)?
    var hotCornerSettingsDidChange: (() -> Void)?

    init() {
        var loadedState = store.load()
        if loadedState.migrateForCurrentVersion() {
            store.save(loadedState)
        }
        self.state = loadedState
        self.gridColumns = loadedState.gridColumns
        self.gridRows = loadedState.gridRows
        self.usesVerticalScroll = loadedState.usesVerticalScroll
        self.launchesFullScreen = loadedState.launchesFullScreen
        self.backgroundStyle = loadedState.backgroundStyle
        self.backgroundTintOpacity = loadedState.backgroundTintOpacity
        self.backgroundBlurStrength = loadedState.backgroundBlurStrength
        self.iconStyle = loadedState.iconStyle
        self.colorSchemePreference = loadedState.colorSchemePreference
        self.customSourcePaths = loadedState.customSourcePaths
        self.customAppPaths = loadedState.customAppPaths
        self.hotCornerEnabled = loadedState.hotCornerEnabled
        self.hotCorner = loadedState.hotCorner
        self.hotCornerCloseEnabled = loadedState.hotCornerCloseEnabled
        self.hotCornerClose = loadedState.hotCornerClose
        self.hotCornerTriggerDelay = loadedState.hotCornerTriggerDelay
        self.displayPolicy = loadedState.displayPolicy
        self.pinnedDisplayID = loadedState.pinnedDisplayID
        self.lastUsedDisplayID = loadedState.lastUsedDisplayID
        self.hideNames = loadedState.hideNames
        self.showHiddenAppsInSearch = loadedState.showHiddenAppsInSearch
        self.showDockIcon = loadedState.showDockIcon
        self.showMenuBarIcon = loadedState.showMenuBarIcon
        self.hideSystemDock = loadedState.hideSystemDock
        self.returnToFirstPageOnOpen = loadedState.returnToFirstPageOnOpen
        self.enableF4Shortcut = loadedState.enableF4Shortcut
        self.enableCommandOptionSpaceShortcut = loadedState.enableCommandOptionSpaceShortcut
        self.enableTrackpadGesture = loadedState.enableTrackpadGesture
        self.trackpadGestureSensitivity = loadedState.trackpadGestureSensitivity
        self.enableOptionUninstallMode = loadedState.enableOptionUninstallMode
        self.sortMethod = loadedState.sortMethod
        self.sortDirection = loadedState.sortDirection
        self.folders = loadedState.folders
        self.folderPlacement = loadedState.folderPlacement
        self.sortsFolderContents = loadedState.sortsFolderContents
        self.autoRefreshIcons = loadedState.autoRefreshIcons

        let cachedApps = store.loadCachedApps()
        if !cachedApps.isEmpty {
            self.apps = applyState(to: cachedApps)
            clampCurrentPage()
            self.statusMessage = "\(self.apps.count) cached apps"
        }
        updateHotCornerMonitor()
    }

    var visibleApps: [AppInfo] {
        let isSearching = !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return filteredApps(includeHidden: showHiddenAppsInSearch && isSearching)
    }

    var hiddenApps: [AppInfo] {
        apps
            .filter(\.isHidden)
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    var pageSize: Int {
        max(1, gridColumns * gridRows)
    }

    var visibleItems: [LauncherDisplayItem] {
        let needle = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !needle.isEmpty {
            return visibleApps.map { .app($0) }
        }

        let folderedIDs = Set(folders.flatMap(\.appIDs))
        let appMap = Dictionary(uniqueKeysWithValues: apps.map { ($0.id, $0) })
        let folderMap = Dictionary(uniqueKeysWithValues: folders.map { ($0.id, $0) })
        var emitted = Set<String>()
        var items: [LauncherDisplayItem] = []

        func appendItem(id: String) {
            guard !emitted.contains(id) else {
                return
            }

            if let folder = folderMap[id] {
                let folderApps = folder.appIDs.compactMap { appMap[$0] }.filter { !$0.isHidden }
                guard !folderApps.isEmpty else {
                    return
                }
                items.append(.folder(folder, folderApps))
                emitted.insert(id)
                return
            }

            guard let app = appMap[id], !app.isHidden, !folderedIDs.contains(app.id) else {
                return
            }
            items.append(.app(app))
            emitted.insert(id)
        }

        state.orderedIDs.forEach { appendItem(id: $0) }

        for folder in folders.sorted(by: { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }) {
            appendItem(id: folder.id)
        }

        for app in apps where !app.isHidden && !folderedIDs.contains(app.id) {
            appendItem(id: app.id)
        }

        return items
    }

    var visiblePages: [[LauncherDisplayItem]] {
        let items = visibleItems
        return stride(from: 0, to: items.count, by: pageSize).map { start in
            Array(items[start..<min(start + pageSize, items.count)])
        }
    }

    var activePageApps: [AppInfo] {
        let appPages = stride(from: 0, to: visibleApps.count, by: pageSize).map { start in
            Array(visibleApps[start..<min(start + pageSize, visibleApps.count)])
        }
        guard !appPages.isEmpty else {
            return []
        }
        let index = min(max(currentPage, 0), appPages.count - 1)
        return appPages[index]
    }

    var openedFolder: LaunchFolder? {
        guard let openedFolderID else {
            return nil
        }
        return folders.first { $0.id == openedFolderID }
    }

    var openedFolderApps: [AppInfo] {
        guard let openedFolder else {
            return []
        }
        let appMap = Dictionary(uniqueKeysWithValues: apps.map { ($0.id, $0) })
        return openedFolder.appIDs.compactMap { appMap[$0] }.filter { !$0.isHidden }
    }

    func refreshApps() async {
        isRefreshing = true
        statusMessage = "Indexing applications..."

        let extraRoots = state.customSourcePaths.map {
            URL(fileURLWithPath: NSString(string: $0).expandingTildeInPath, isDirectory: true)
        }
        let extraApps = state.customAppPaths.map {
            URL(fileURLWithPath: NSString(string: $0).expandingTildeInPath)
        }
        let scannedApps = await Task.detached(priority: .userInitiated) {
            AppScanner().scan(extraRoots: extraRoots, extraApps: extraApps)
        }.value

        store.saveCachedApps(scannedApps)
        apps = applyState(to: scannedApps)
        if autoRefreshIcons {
            NotificationCenter.default.post(name: .launchGridRefreshIcon, object: nil)
        }
        removeMissingAppsFromFolders()
        clampCurrentPage()
        isRefreshing = false
        statusMessage = "\(apps.count) apps indexed"
    }

    func launch(_ app: AppInfo) {
        let url = URL(fileURLWithPath: app.launchPath)
        let configuration = NSWorkspace.OpenConfiguration()

        NSWorkspace.shared.openApplication(at: url, configuration: configuration) { [weak self] _, error in
            Task { @MainActor in
                if let error {
                    self?.statusMessage = "Could not launch \(app.displayName): \(error.localizedDescription)"
                    return
                }

                self?.markLaunched(app)
                self?.statusMessage = "Launched \(app.displayName)"
                NSApp.hide(nil)
            }
        }
    }

    func hide(_ app: AppInfo) {
        state.hiddenIDs.insert(app.id)
        updateApp(app.id) { $0.isHidden = true }
        saveStateFromApps()
        clampCurrentPage()
        statusMessage = "Hidden \(app.displayName)"
    }

    func show(_ app: AppInfo) {
        state.hiddenIDs.remove(app.id)
        updateApp(app.id) { $0.isHidden = false }
        saveStateFromApps()
        statusMessage = "Restored \(app.displayName)"
    }

    func createFolder(containing app: AppInfo) {
        guard !app.isHidden else {
            return
        }

        let originalOrder = currentItemOrder()
        let affectedFolderIDs = removeAppFromAllFolders(app.id)
        let folder = LaunchFolder.make(name: "New Folder", appIDs: [app.id])
        folders.append(folder)
        state.folders = folders
        affectedFolderIDs.forEach { dissolveSingleAppFolderIfNeeded($0) }

        var order = originalOrder
        if let index = order.firstIndex(of: app.id) {
            order[index] = folder.id
        } else {
            order.append(folder.id)
        }
        state.orderedIDs = order
        saveStateFromApps()
        openedFolderID = folder.id
        clampCurrentPage()
        statusMessage = "Created folder"
    }

    func createFolder(with firstID: String, and secondID: String) {
        guard firstID != secondID,
              let first = apps.first(where: { $0.id == firstID }),
              let second = apps.first(where: { $0.id == secondID }),
              !first.isHidden,
              !second.isHidden else {
            return
        }

        let originalOrder = currentItemOrder()
        let affectedFolderIDs = removeAppFromAllFolders(firstID) + removeAppFromAllFolders(secondID)
        let folder = LaunchFolder.make(name: "New Folder", appIDs: [firstID, secondID])
        folders.append(folder)
        state.folders = folders
        affectedFolderIDs.forEach { dissolveSingleAppFolderIfNeeded($0) }

        var order = originalOrder.filter { $0 != secondID }
        if let index = order.firstIndex(of: firstID) {
            order[index] = folder.id
        } else {
            order.append(folder.id)
        }
        state.orderedIDs = order
        saveStateFromApps()
        openedFolderID = folder.id
        clampCurrentPage()
        statusMessage = "Created folder"
    }

    func addApp(_ app: AppInfo, toFolder folderID: String) {
        guard folders.contains(where: { $0.id == folderID }) else {
            return
        }

        let originalOrder = currentItemOrder()
        let affectedFolderIDs = removeAppFromAllFolders(app.id)
        guard let targetFolderIndex = folders.firstIndex(where: { $0.id == folderID }) else {
            return
        }
        folders[targetFolderIndex].appIDs.append(app.id)
        state.folders = folders
        state.orderedIDs = originalOrder.filter { $0 != app.id }
        affectedFolderIDs.forEach { dissolveSingleAppFolderIfNeeded($0) }
        saveStateFromApps()
        statusMessage = "Added \(app.displayName) to folder"
    }

    func moveApp(_ app: AppInfo, toFolder folderID: String) {
        addApp(app, toFolder: folderID)
    }

    func moveAppToTopLevel(_ app: AppInfo) {
        let affectedFolderIDs = removeAppFromAllFolders(app.id)
        affectedFolderIDs.forEach { dissolveSingleAppFolderIfNeeded($0) }
        var order = currentItemOrder()
        if !order.contains(app.id) {
            order.append(app.id)
        }
        state.orderedIDs = uniqueOrder(order)
        saveStateFromApps()
        clampCurrentPage()
        statusMessage = "Moved \(app.displayName) to top level"
    }

    func removeAppFromFolder(_ app: AppInfo) {
        let affectedFolderIDs = removeAppFromAllFolders(app.id)
        affectedFolderIDs.forEach { dissolveSingleAppFolderIfNeeded($0) }
        var order = currentItemOrder()
        if !order.contains(app.id) {
            order.append(app.id)
        }
        state.orderedIDs = order
        saveStateFromApps()
        statusMessage = "Removed \(app.displayName) from folder"
    }

    func renameFolder(_ folder: LaunchFolder, to newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let index = folders.firstIndex(where: { $0.id == folder.id }) else {
            return
        }
        folders[index].name = trimmed
        state.folders = folders
        saveSettings()
        statusMessage = "Renamed folder"
    }

    func openFolder(_ folderID: String) {
        openedFolderID = folderID
    }

    func closeFolder() {
        openedFolderID = nil
    }

    func ungroupFolder(_ folder: LaunchFolder) {
        let originalOrder = currentItemOrder()
        folders.removeAll { $0.id == folder.id }
        state.folders = folders

        var order = originalOrder
        if let index = order.firstIndex(of: folder.id) {
            order.remove(at: index)
            order.insert(contentsOf: folder.appIDs, at: index)
        } else {
            order.append(contentsOf: folder.appIDs)
        }
        state.orderedIDs = order
        openedFolderID = nil
        saveStateFromApps()
        clampCurrentPage()
        statusMessage = "Ungrouped folder"
    }

    func ungroupAllFolders() {
        let originalOrder = currentItemOrder()
        let releasedByFolder = Dictionary(uniqueKeysWithValues: folders.map { ($0.id, $0.appIDs) })
        folders = []
        state.folders = []
        var order: [String] = []
        for id in originalOrder {
            if let releasedIDs = releasedByFolder[id] {
                order.append(contentsOf: releasedIDs)
            } else {
                order.append(id)
            }
        }
        state.orderedIDs = uniqueOrder(order)
        openedFolderID = nil
        saveStateFromApps()
        clampCurrentPage()
        statusMessage = "Ungrouped all folders"
    }

    func rename(_ app: AppInfo, to newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed == app.name {
            state.customNames.removeValue(forKey: app.id)
            updateApp(app.id) { $0.customName = nil }
        } else {
            state.customNames[app.id] = trimmed
            updateApp(app.id) { $0.customName = trimmed }
        }
        saveStateFromApps()
        statusMessage = "Renamed \(app.name)"
    }

    func resetName(_ app: AppInfo) {
        state.customNames.removeValue(forKey: app.id)
        updateApp(app.id) { $0.customName = nil }
        saveStateFromApps()
        statusMessage = "Reset \(app.name)"
    }

    func revealInFinder(_ app: AppInfo) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: app.launchPath)])
    }

    func refreshIcon(for app: AppInfo) {
        NotificationCenter.default.post(name: .launchGridRefreshIcon, object: app.id)
        statusMessage = "Refreshed icon for \(app.displayName)"
    }

    func checkForUpdates(_ app: AppInfo) {
        let bundle = Bundle(url: URL(fileURLWithPath: app.launchPath))
        let feed = bundle?.infoDictionary?["SUFeedURL"] as? String
            ?? bundle?.infoDictionary?["SparkleFeedURL"] as? String

        guard let feed, let url = URL(string: feed) else {
            statusMessage = "No update feed found for \(app.displayName)"
            return
        }

        NSWorkspace.shared.open(url)
        statusMessage = "Opened update feed for \(app.displayName)"
    }

    func moveAppToTrash(_ app: AppInfo) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Move \(app.displayName) to Trash?"
        alert.informativeText = app.path
        alert.addButton(withTitle: "Move to Trash")
        alert.addButton(withTitle: "Cancel")

        guard alert.runModal() == .alertFirstButtonReturn else {
            return
        }

        do {
            try AppTrashManager().moveToTrash(app)
            removeTrashedApp(app)
            statusMessage = "Moved \(app.displayName) to Trash"
        } catch {
            statusMessage = "Move to Trash failed: \(error.localizedDescription)"
        }
    }

    func completeUninstall(_ app: AppInfo) {
        let relatedItems = AppTrashManager().relatedItems(for: app)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Completely uninstall \(app.displayName)?"
        alert.informativeText = uninstallPreviewText(for: app, relatedItems: relatedItems)
        alert.addButton(withTitle: relatedItems.isEmpty ? "Move App to Trash" : "Move App and Related Files to Trash")
        alert.addButton(withTitle: "Cancel")

        guard alert.runModal() == .alertFirstButtonReturn else {
            return
        }

        do {
            try AppTrashManager().moveToTrash(app, includingRelatedItems: relatedItems, resolveAliasApp: true)
            removeTrashedApp(app)
            statusMessage = relatedItems.isEmpty
                ? "Moved \(app.displayName) to Trash"
                : "Completely uninstalled \(app.displayName)"
        } catch {
            statusMessage = "Complete uninstall failed: \(error.localizedDescription)"
        }
    }

    func addToDock(_ app: AppInfo) {
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = "Add \(app.displayName) to Dock?"
        alert.informativeText = app.path
        alert.addButton(withTitle: "Add to Dock")
        alert.addButton(withTitle: "Cancel")

        guard alert.runModal() == .alertFirstButtonReturn else {
            return
        }

        do {
            try DockManager().addToDock(app)
            statusMessage = "Added \(app.displayName) to Dock"
        } catch {
            statusMessage = "Add to Dock failed: \(error.localizedDescription)"
        }
    }

    func launchFirstVisibleApp() {
        guard let app = visibleApps.first else {
            return
        }
        launch(app)
    }

    func moveItem(_ draggedID: String, before targetID: String) {
        guard draggedID != targetID else {
            return
        }

        var itemOrder = currentItemOrder()
        guard itemOrder.contains(draggedID), itemOrder.contains(targetID) else {
            return
        }

        itemOrder.removeAll { $0 == draggedID }
        let targetIndex = itemOrder.firstIndex(of: targetID) ?? itemOrder.endIndex
        itemOrder.insert(draggedID, at: targetIndex)

        state.orderedIDs = uniqueOrder(itemOrder)
        apps = applyState(to: apps)
        saveStateFromApps()
    }

    func moveItem(_ draggedID: String, toIndex requestedIndex: Int) {
        var itemOrder = currentItemOrder()
        guard let originalIndex = itemOrder.firstIndex(of: draggedID) else {
            return
        }

        itemOrder.remove(at: originalIndex)
        let adjustedIndex = originalIndex < requestedIndex ? requestedIndex - 1 : requestedIndex
        let insertionIndex = min(max(adjustedIndex, 0), itemOrder.count)
        itemOrder.insert(draggedID, at: insertionIndex)

        state.orderedIDs = uniqueOrder(itemOrder)
        apps = applyState(to: apps)
        saveStateFromApps()
        clampCurrentPage()
        statusMessage = "Moved item"
    }

    func moveApp(_ draggedID: String, before targetID: String) {
        moveItem(draggedID, before: targetID)
    }

    func moveAppInFolder(_ appID: String, folderID: String, toIndex requestedIndex: Int) {
        guard let folderIndex = folders.firstIndex(where: { $0.id == folderID }),
              let currentIndex = folders[folderIndex].appIDs.firstIndex(of: appID) else {
            return
        }

        var ids = folders[folderIndex].appIDs
        ids.remove(at: currentIndex)
        let adjustedIndex = currentIndex < requestedIndex ? requestedIndex - 1 : requestedIndex
        ids.insert(appID, at: min(max(adjustedIndex, 0), ids.count))
        folders[folderIndex].appIDs = uniqueOrder(ids)
        state.folders = folders
        saveStateFromApps()
        statusMessage = "Moved app in folder"
    }

    func nextPage() {
        let next = min(currentPage + 1, max(visiblePages.count - 1, 0))
        currentPage = next
        statusMessage = "Page \(next + 1) of \(max(visiblePages.count, 1))"
    }

    func previousPage() {
        let previous = max(currentPage - 1, 0)
        currentPage = previous
        statusMessage = "Page \(previous + 1) of \(max(visiblePages.count, 1))"
    }

    func setPage(_ page: Int) {
        let selected = min(max(page, 0), max(visiblePages.count - 1, 0))
        currentPage = selected
        statusMessage = "Page \(selected + 1) of \(max(visiblePages.count, 1))"
    }

    func setGridColumns(_ value: Int) {
        gridColumns = min(max(value, 5), 10)
        state.gridColumns = gridColumns
        saveSettings()
        clampCurrentPage()
    }

    func setGridRows(_ value: Int) {
        gridRows = min(max(value, 3), 6)
        state.gridRows = gridRows
        saveSettings()
        clampCurrentPage()
    }

    func setGridPreset(columns: Int, rows: Int) {
        gridColumns = min(max(columns, 5), 10)
        gridRows = min(max(rows, 3), 6)
        state.gridColumns = gridColumns
        state.gridRows = gridRows
        saveSettings()
        clampCurrentPage()
    }

    func setUsesVerticalScroll(_ value: Bool) {
        usesVerticalScroll = value
        state.usesVerticalScroll = value
        saveSettings()
    }

    func setBackgroundStyle(_ value: LauncherBackgroundStyle) {
        backgroundStyle = value
        state.backgroundStyle = value
        saveSettings()
    }

    func setBackgroundTintOpacity(_ value: Double) {
        backgroundTintOpacity = min(max(value, 0), 0.45)
        state.backgroundTintOpacity = backgroundTintOpacity
        saveSettings()
    }

    func setBackgroundBlurStrength(_ value: Double) {
        backgroundBlurStrength = min(max(value, 0.30), 1.00)
        state.backgroundBlurStrength = backgroundBlurStrength
        saveSettings()
    }

    func setIconStyle(_ value: LauncherIconStyle) {
        iconStyle = value
        state.iconStyle = value
        saveSettings()
    }

    func setColorSchemePreference(_ value: LauncherColorSchemePreference) {
        colorSchemePreference = value
        state.colorSchemePreference = value
        saveSettings()
    }

    func setLaunchesFullScreen(_ value: Bool) {
        launchesFullScreen = value
        state.launchesFullScreen = value
        saveSettings()
        systemIntegrationDidChange?()
    }

    func setHotCornerEnabled(_ value: Bool) {
        hotCornerEnabled = value
        state.hotCornerEnabled = value
        updateHotCornerMonitor()
        saveSettings()
    }

    func setHotCorner(_ value: HotCorner) {
        hotCorner = value
        state.hotCorner = value
        updateHotCornerMonitor()
        saveSettings()
    }

    func setHotCornerCloseEnabled(_ value: Bool) {
        hotCornerCloseEnabled = value
        state.hotCornerCloseEnabled = value
        updateHotCornerMonitor()
        saveSettings()
    }

    func setHotCornerClose(_ value: HotCorner) {
        hotCornerClose = value
        state.hotCornerClose = value
        updateHotCornerMonitor()
        saveSettings()
    }

    func setHotCornerTriggerDelay(_ value: Double) {
        hotCornerTriggerDelay = min(max(value, 0.0), 1.20)
        state.hotCornerTriggerDelay = hotCornerTriggerDelay
        updateHotCornerMonitor()
        saveSettings()
    }

    func setDisplayPolicy(_ value: LauncherDisplayPolicy) {
        displayPolicy = value
        state.displayPolicy = value
        saveSettings()
        systemIntegrationDidChange?()
    }

    func pinCurrentDisplay() {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        pinnedDisplayID = screen?.displayID
        state.pinnedDisplayID = pinnedDisplayID
        displayPolicy = .pinnedDisplay
        state.displayPolicy = .pinnedDisplay
        saveSettings()
        systemIntegrationDidChange?()
        statusMessage = pinnedDisplayID == nil ? "No display found to pin" : "Pinned current display"
    }

    func setLastUsedDisplayID(_ value: UInt32?) {
        lastUsedDisplayID = value
        state.lastUsedDisplayID = value
        saveSettings()
    }

    func setHideNames(_ value: Bool) {
        hideNames = value
        state.hideNames = value
        saveSettings()
    }

    func setShowHiddenAppsInSearch(_ value: Bool) {
        showHiddenAppsInSearch = value
        state.showHiddenAppsInSearch = value
        saveSettings()
    }

    func setShowDockIcon(_ value: Bool) {
        showDockIcon = value
        state.showDockIcon = value
        ensureVisibleEntryPoint(preferMenuBar: true)
        saveSettings()
        systemIntegrationDidChange?()
    }

    func setShowMenuBarIcon(_ value: Bool) {
        showMenuBarIcon = value
        state.showMenuBarIcon = value
        ensureVisibleEntryPoint(preferMenuBar: false)
        saveSettings()
        systemIntegrationDidChange?()
    }

    func setHideSystemDock(_ value: Bool) {
        hideSystemDock = value
        state.hideSystemDock = value
        saveSettings()
        systemIntegrationDidChange?()
    }

    func setReturnToFirstPageOnOpen(_ value: Bool) {
        returnToFirstPageOnOpen = value
        state.returnToFirstPageOnOpen = value
        saveSettings()
    }

    func setEnableF4Shortcut(_ value: Bool) {
        enableF4Shortcut = value
        state.enableF4Shortcut = value
        saveSettings()
        hotKeysDidChange?()
    }

    func setEnableCommandOptionSpaceShortcut(_ value: Bool) {
        enableCommandOptionSpaceShortcut = value
        state.enableCommandOptionSpaceShortcut = value
        saveSettings()
        hotKeysDidChange?()
    }

    func setEnableTrackpadGesture(_ value: Bool) {
        enableTrackpadGesture = value
        state.enableTrackpadGesture = value
        saveSettings()
        gestureSettingsDidChange?()
    }

    func setTrackpadGestureSensitivity(_ value: Double) {
        trackpadGestureSensitivity = min(max(value, 0.18), 0.70)
        state.trackpadGestureSensitivity = trackpadGestureSensitivity
        saveSettings()
        gestureSettingsDidChange?()
    }

    func setEnableOptionUninstallMode(_ value: Bool) {
        enableOptionUninstallMode = value
        state.enableOptionUninstallMode = value
        saveSettings()
    }

    func setSortMethod(_ value: LayoutSortMethod) {
        sortMethod = value
        state.sortMethod = value
        saveSettings()
    }

    func setSortDirection(_ value: LayoutSortDirection) {
        sortDirection = value
        state.sortDirection = value
        saveSettings()
    }

    func setFolderPlacement(_ value: FolderPlacement) {
        folderPlacement = value
        state.folderPlacement = value
        saveSettings()
    }

    func setSortsFolderContents(_ value: Bool) {
        sortsFolderContents = value
        state.sortsFolderContents = value
        saveSettings()
    }

    func setAutoRefreshIcons(_ value: Bool) {
        autoRefreshIcons = value
        state.autoRefreshIcons = value
        saveSettings()
    }

    func addCustomSource() {
        let panel = NSOpenPanel()
        panel.title = "Choose an application folder"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false

        guard panel.runModal() == .OK, let url = panel.url else {
            return
        }

        let path = url.path
        guard !customSourcePaths.contains(path) else {
            statusMessage = "Source already exists"
            return
        }

        customSourcePaths.append(path)
        state.customSourcePaths = customSourcePaths
        saveSettings()
        Task {
            await refreshApps()
        }
    }

    func addCustomApp(url: URL) {
        let allowedExtensions = ["app", "alias"]
        let isSymlink = ((try? url.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink) == true
        guard allowedExtensions.contains(url.pathExtension) || isSymlink else {
            statusMessage = "Only .app bundles or aliases can be added"
            return
        }

        let path = url.path
        guard !customAppPaths.contains(path) else {
            statusMessage = "App already exists"
            return
        }

        customAppPaths.append(path)
        state.customAppPaths = customAppPaths
        saveSettings()
        Task {
            await refreshApps()
        }
        statusMessage = "Added \(url.deletingPathExtension().lastPathComponent)"
    }

    func chooseCustomApp() {
        let panel = NSOpenPanel()
        panel.title = "Choose an application or alias"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.resolvesAliases = false
        var contentTypes: [UTType] = [.applicationBundle]
        if let aliasType = UTType(filenameExtension: "alias") {
            contentTypes.append(aliasType)
        }
        panel.allowedContentTypes = contentTypes

        guard panel.runModal() == .OK, let url = panel.url else {
            return
        }
        addCustomApp(url: url)
    }

    func removeCustomApp(_ path: String) {
        customAppPaths.removeAll { $0 == path }
        state.customAppPaths = customAppPaths
        saveSettings()
        Task {
            await refreshApps()
        }
    }

    func openAccessibilitySettings() {
        openSystemSettings(path: "Privacy_Accessibility")
    }

    func openFullDiskAccessSettings() {
        openSystemSettings(path: "Privacy_AllFiles")
    }

    func revealLaunchGridBundle() {
        if let bundleURL = Bundle.main.bundleURL as URL? {
            NSWorkspace.shared.activateFileViewerSelecting([bundleURL])
        }
    }

    func removeCustomSource(_ path: String) {
        customSourcePaths.removeAll { $0 == path }
        state.customSourcePaths = customSourcePaths
        saveSettings()
        Task {
            await refreshApps()
        }
    }

    func importNativeLaunchpadLayout() {
        do {
            let nativeOrder = try NativeLaunchpadImporter().orderedBundleIdentifiers()
            let knownIDs = Set(apps.map(\.id))
            let importedIDs = nativeOrder.filter { knownIDs.contains($0) }
            let remainingIDs = apps
                .map(\.id)
                .filter { !importedIDs.contains($0) }

            guard !importedIDs.isEmpty else {
                statusMessage = "No matching native Launchpad apps found"
                return
            }

            folders = []
            state.folders = []
            openedFolderID = nil
            state.orderedIDs = importedIDs + remainingIDs
            apps = applyState(to: apps)
            saveStateFromApps()
            clampCurrentPage()
            statusMessage = "Imported \(importedIDs.count) native Launchpad positions"
        } catch {
            statusMessage = "Import failed: \(error.localizedDescription)"
        }
    }

    func importLaunchOSLayout() {
        do {
            let imported = try LaunchOSLayoutImporter().importLayout(knownApps: apps)
            let knownIDs = Set(apps.map(\.id))
            let importedFolderedIDs = Set(imported.folders.flatMap(\.appIDs))
            let importedTopLevelIDs = Set(imported.orderedIDs)
            let remainingIDs = apps
                .map(\.id)
                .filter { !importedTopLevelIDs.contains($0) && !importedFolderedIDs.contains($0) }

            folders = imported.folders
            state.folders = folders
            state.hiddenIDs = imported.hiddenIDs.intersection(knownIDs)
            state.customNames.merge(imported.customNames) { _, importedName in importedName }
            state.orderedIDs = imported.orderedIDs + remainingIDs
            openedFolderID = nil
            apps = applyState(to: apps)
            saveStateFromApps()
            clampCurrentPage()
            statusMessage = "Imported \(imported.orderedIDs.count) LaunchOS items and \(imported.folders.count) folders"
        } catch {
            statusMessage = "LaunchOS import failed: \(error.localizedDescription)"
        }
    }

    func resetLayout() {
        folders = []
        state.folders = []
        openedFolderID = nil
        state.orderedIDs = apps
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            .map(\.id)
        apps = applyState(to: apps)
        saveStateFromApps()
        currentPage = 0
        statusMessage = "Layout reset"
    }

    func reorganizeLayout() {
        if sortsFolderContents {
            folders = folders.map { folder in
                var updated = folder
                updated.appIDs = folder.appIDs.sorted { lhsID, rhsID in
                    guard let lhs = apps.first(where: { $0.id == lhsID }),
                          let rhs = apps.first(where: { $0.id == rhsID }) else {
                        return lhsID < rhsID
                    }
                    return compare(lhs, rhs, method: sortMethod, direction: sortDirection)
                }
                return updated
            }
            state.folders = folders
        }

        let visibleSorted = apps
            .filter { !$0.isHidden }
            .filter { !folderedAppIDs().contains($0.id) }
            .sorted { compare($0, $1, method: sortMethod, direction: sortDirection) }
            .map(\.id)
        let folderIDs = folders
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            .map(\.id)
        let hiddenIDs = apps
            .filter(\.isHidden)
            .sorted { compare($0, $1, method: .name, direction: .ascending) }
            .map(\.id)

        switch folderPlacement {
        case .beforeApps:
            state.orderedIDs = folderIDs + visibleSorted + hiddenIDs
        case .afterApps:
            state.orderedIDs = visibleSorted + folderIDs + hiddenIDs
        case .keepPosition:
            let existingFolderIDs = Set(folderIDs)
            let previousFolders = currentItemOrder().filter { existingFolderIDs.contains($0) }
            let missingFolders = folderIDs.filter { !previousFolders.contains($0) }
            state.orderedIDs = previousFolders + missingFolders + visibleSorted + hiddenIDs
        }
        apps = applyState(to: apps)
        saveStateFromApps()
        clampCurrentPage()
        statusMessage = "Reorganized by \(sortMethod.title)"
    }

    func exportBackup() {
        let panel = NSSavePanel()
        panel.title = "Export LaunchGrid Backup"
        panel.nameFieldStringValue = "LaunchGrid Backup.launchgrid"
        if let backupType = UTType(filenameExtension: "launchgrid") {
            panel.allowedContentTypes = [backupType]
        }

        guard panel.runModal() == .OK, let url = panel.url else {
            return
        }

        do {
            try LaunchGridBackupManager().export(state: state, to: url)
            statusMessage = "Backup exported"
        } catch {
            statusMessage = "Export failed: \(error.localizedDescription)"
        }
    }

    func importBackup() {
        let panel = NSOpenPanel()
        panel.title = "Import LaunchGrid Backup"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if let backupType = UTType(filenameExtension: "launchgrid") {
            panel.allowedContentTypes = [backupType, .json]
        }

        guard panel.runModal() == .OK, let url = panel.url else {
            return
        }

        do {
            var importedState = try LaunchGridBackupManager().importBackup(from: url)
            _ = importedState.migrateForCurrentVersion()
            if !importedState.showDockIcon && !importedState.showMenuBarIcon {
                importedState.showMenuBarIcon = true
            }
            state = importedState
            publishSettings(from: importedState)
            apps = applyState(to: apps)
            removeMissingAppsFromFolders()
            saveSettings()
            systemIntegrationDidChange?()
            hotKeysDidChange?()
            gestureSettingsDidChange?()
            clampCurrentPage()
            statusMessage = "Backup imported"
        } catch {
            statusMessage = "Import failed: \(error.localizedDescription)"
        }
    }

    private func filteredApps(includeHidden: Bool) -> [AppInfo] {
        SearchMatcher.rankedApps(apps, query: searchText, includeHidden: includeHidden)
    }

    private func applyState(to scannedApps: [AppInfo]) -> [AppInfo] {
        let orderMap = Dictionary(uniqueKeysWithValues: state.orderedIDs.enumerated().map { ($0.element, $0.offset) })
        var changedAddedDates = false
        let now = Date()

        let updatedApps = scannedApps.map { app in
            var updated = app
            updated.customName = state.customNames[app.id]
            updated.isHidden = state.hiddenIDs.contains(app.id)
            updated.lastLaunchedAt = state.lastLaunchDates[app.id]
            if let addedAt = state.appAddedDates[app.id] {
                updated.addedAt = addedAt
            } else {
                let inferredDate = app.installDate ?? app.contentModificationDate ?? now
                state.appAddedDates[app.id] = inferredDate
                updated.addedAt = inferredDate
                changedAddedDates = true
            }
            updated.order = orderMap[app.id] ?? (state.orderedIDs.count + app.order)
            return updated
        }

        if changedAddedDates {
            store.save(state)
        }

        return updatedApps
        .sorted { lhs, rhs in
            if lhs.order != rhs.order {
                return lhs.order < rhs.order
            }
            return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
        }
        .enumerated()
        .map { index, app in
            var updated = app
            updated.order = index
            return updated
        }
    }

    private func updateApp(_ id: String, mutate: (inout AppInfo) -> Void) {
        guard let index = apps.firstIndex(where: { $0.id == id }) else {
            return
        }
        mutate(&apps[index])
    }

    private func markLaunched(_ app: AppInfo) {
        let now = Date()
        state.lastLaunchDates[app.id] = now
        updateApp(app.id) { $0.lastLaunchedAt = now }
        saveStateFromApps()
    }

    private func removeTrashedApp(_ app: AppInfo) {
        removeAppFromAllFolders(app.id)
        apps.removeAll { $0.id == app.id }
        state.hiddenIDs.remove(app.id)
        state.customNames.removeValue(forKey: app.id)
        state.lastLaunchDates.removeValue(forKey: app.id)
        state.appAddedDates.removeValue(forKey: app.id)
        state.orderedIDs.removeAll { $0 == app.id }
        saveStateFromApps()
        clampCurrentPage()
    }

    private func saveStateFromApps() {
        state.hiddenIDs = Set(apps.filter(\.isHidden).map(\.id))
        state.orderedIDs = currentItemOrder()
        state.folders = folders
        state.appAddedDates = Dictionary(
            uniqueKeysWithValues: apps.compactMap { app in
                guard let addedAt = app.addedAt else {
                    return nil
                }
                return (app.id, addedAt)
            }
        )
        state.lastLaunchDates = Dictionary(
            uniqueKeysWithValues: apps.compactMap { app in
                guard let lastLaunchedAt = app.lastLaunchedAt else {
                    return nil
                }
                return (app.id, lastLaunchedAt)
            }
        )
        state.customNames = Dictionary(
            uniqueKeysWithValues: apps.compactMap { app in
                guard let customName = app.customName else {
                    return nil
                }
                return (app.id, customName)
            }
        )
        saveSettings()
    }

    private func saveSettings() {
        ensureVisibleEntryPoint(preferMenuBar: true)
        state.gridColumns = gridColumns
        state.gridRows = gridRows
        state.usesVerticalScroll = usesVerticalScroll
        state.launchesFullScreen = launchesFullScreen
        state.backgroundStyle = backgroundStyle
        state.backgroundTintOpacity = backgroundTintOpacity
        state.backgroundBlurStrength = backgroundBlurStrength
        state.iconStyle = iconStyle
        state.colorSchemePreference = colorSchemePreference
        state.hotCornerEnabled = hotCornerEnabled
        state.hotCorner = hotCorner
        state.hotCornerCloseEnabled = hotCornerCloseEnabled
        state.hotCornerClose = hotCornerClose
        state.hotCornerTriggerDelay = hotCornerTriggerDelay
        state.displayPolicy = displayPolicy
        state.pinnedDisplayID = pinnedDisplayID
        state.lastUsedDisplayID = lastUsedDisplayID
        state.interactionModelVersion = LaunchGridState.currentInteractionModelVersion
        state.hideNames = hideNames
        state.showHiddenAppsInSearch = showHiddenAppsInSearch
        state.showDockIcon = showDockIcon
        state.showMenuBarIcon = showMenuBarIcon
        state.hideSystemDock = hideSystemDock
        state.returnToFirstPageOnOpen = returnToFirstPageOnOpen
        state.enableF4Shortcut = enableF4Shortcut
        state.enableCommandOptionSpaceShortcut = enableCommandOptionSpaceShortcut
        state.enableTrackpadGesture = enableTrackpadGesture
        state.trackpadGestureSensitivity = trackpadGestureSensitivity
        state.enableOptionUninstallMode = enableOptionUninstallMode
        state.sortMethod = sortMethod
        state.sortDirection = sortDirection
        state.folders = folders
        state.folderPlacement = folderPlacement
        state.sortsFolderContents = sortsFolderContents
        state.autoRefreshIcons = autoRefreshIcons
        state.customSourcePaths = customSourcePaths
        state.customAppPaths = customAppPaths
        store.save(state)
    }

    private func ensureVisibleEntryPoint(preferMenuBar: Bool) {
        guard !showDockIcon && !showMenuBarIcon else {
            return
        }

        if preferMenuBar {
            showMenuBarIcon = true
            state.showMenuBarIcon = true
            statusMessage = "Menu bar icon kept on so LaunchGrid stays reachable"
        } else {
            showDockIcon = true
            state.showDockIcon = true
            statusMessage = "Dock icon kept on so LaunchGrid stays reachable"
        }
    }

    private func clampCurrentPage() {
        currentPage = min(max(currentPage, 0), max(visiblePages.count - 1, 0))
    }

    private func publishSettings(from state: LaunchGridState) {
        gridColumns = state.gridColumns
        gridRows = state.gridRows
        usesVerticalScroll = state.usesVerticalScroll
        launchesFullScreen = state.launchesFullScreen
        backgroundStyle = state.backgroundStyle
        backgroundTintOpacity = state.backgroundTintOpacity
        backgroundBlurStrength = state.backgroundBlurStrength
        iconStyle = state.iconStyle
        colorSchemePreference = state.colorSchemePreference
        customSourcePaths = state.customSourcePaths
        customAppPaths = state.customAppPaths
        hotCornerEnabled = state.hotCornerEnabled
        hotCorner = state.hotCorner
        hotCornerCloseEnabled = state.hotCornerCloseEnabled
        hotCornerClose = state.hotCornerClose
        hotCornerTriggerDelay = state.hotCornerTriggerDelay
        displayPolicy = state.displayPolicy
        pinnedDisplayID = state.pinnedDisplayID
        lastUsedDisplayID = state.lastUsedDisplayID
        hideNames = state.hideNames
        showHiddenAppsInSearch = state.showHiddenAppsInSearch
        showDockIcon = state.showDockIcon
        showMenuBarIcon = state.showMenuBarIcon
        hideSystemDock = state.hideSystemDock
        returnToFirstPageOnOpen = state.returnToFirstPageOnOpen
        enableF4Shortcut = state.enableF4Shortcut
        enableCommandOptionSpaceShortcut = state.enableCommandOptionSpaceShortcut
        enableTrackpadGesture = state.enableTrackpadGesture
        trackpadGestureSensitivity = state.trackpadGestureSensitivity
        enableOptionUninstallMode = state.enableOptionUninstallMode
        sortMethod = state.sortMethod
        sortDirection = state.sortDirection
        folders = state.folders
        folderPlacement = state.folderPlacement
        sortsFolderContents = state.sortsFolderContents
        autoRefreshIcons = state.autoRefreshIcons
        updateHotCornerMonitor()
    }

    private func uninstallPreviewText(for app: AppInfo, relatedItems: [URL]) -> String {
        guard !relatedItems.isEmpty else {
            return app.launchPath
        }

        let paths = relatedItems.prefix(12).map(\.path).joined(separator: "\n")
        let remainingCount = max(relatedItems.count - 12, 0)
        let suffix = remainingCount == 0 ? "" : "\n...and \(remainingCount) more"
        return "\(app.launchPath)\n\nRelated files:\n\(paths)\(suffix)"
    }

    private func currentItemOrder() -> [String] {
        let knownAppIDs = Set(apps.map(\.id))
        let knownFolderIDs = Set(folders.map(\.id))
        let folderedIDs = folderedAppIDs()
        var seen = Set<String>()
        var ordered: [String] = []

        for id in state.orderedIDs {
            if knownFolderIDs.contains(id) || (knownAppIDs.contains(id) && !folderedIDs.contains(id)) {
                if seen.insert(id).inserted {
                    ordered.append(id)
                }
            }
        }

        for folder in folders where seen.insert(folder.id).inserted {
            ordered.append(folder.id)
        }

        for app in apps where !folderedIDs.contains(app.id) && seen.insert(app.id).inserted {
            ordered.append(app.id)
        }

        return uniqueOrder(ordered)
    }

    private func folderedAppIDs() -> Set<String> {
        Set(folders.flatMap(\.appIDs))
    }

    @discardableResult
    private func removeAppFromAllFolders(_ appID: String) -> [String] {
        let affectedFolderIDs = folders.filter { $0.appIDs.contains(appID) }.map(\.id)
        folders = folders.compactMap { folder in
            var updated = folder
            updated.appIDs.removeAll { $0 == appID }
            return updated.appIDs.isEmpty ? nil : updated
        }
        state.folders = folders
        return affectedFolderIDs
    }

    private func dissolveSingleAppFolderIfNeeded(_ folderID: String?) {
        guard let folderID,
              let folderIndex = folders.firstIndex(where: { $0.id == folderID }),
              folders[folderIndex].appIDs.count == 1,
              let remainingID = folders[folderIndex].appIDs.first else {
            return
        }

        folders.remove(at: folderIndex)
        state.folders = folders

        var order = state.orderedIDs
        if let orderIndex = order.firstIndex(of: folderID) {
            order[orderIndex] = remainingID
        } else if !order.contains(remainingID) {
            order.append(remainingID)
        }
        state.orderedIDs = uniqueOrder(order)

        if openedFolderID == folderID {
            openedFolderID = nil
        }
    }

    private func removeMissingAppsFromFolders() {
        let knownIDs = Set(apps.map(\.id))
        var order = state.orderedIDs
        let cleanedFolders = folders.compactMap { folder -> LaunchFolder? in
            var updated = folder
            updated.appIDs = folder.appIDs.filter { knownIDs.contains($0) }
            if updated.appIDs.count == 1, let remainingID = updated.appIDs.first {
                if let orderIndex = order.firstIndex(of: updated.id) {
                    order[orderIndex] = remainingID
                }
                return nil
            }
            return updated.appIDs.isEmpty ? nil : updated
        }

        if cleanedFolders != folders {
            folders = cleanedFolders
            state.folders = cleanedFolders
            state.orderedIDs = uniqueOrder(order)
            saveSettings()
        }
    }

    private func uniqueOrder(_ ids: [String]) -> [String] {
        var seen = Set<String>()
        return ids.filter { seen.insert($0).inserted }
    }

    private func openSystemSettings(path: String) {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(path)") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    private func compare(
        _ lhs: AppInfo,
        _ rhs: AppInfo,
        method: LayoutSortMethod,
        direction: LayoutSortDirection
    ) -> Bool {
        let result: ComparisonResult

        switch method {
        case .name:
            result = lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName)
        case .category:
            let lhsValue = lhs.category ?? ""
            let rhsValue = rhs.category ?? ""
            result = lhsValue.localizedCaseInsensitiveCompare(rhsValue)
        case .recentlyLaunched:
            let lhsDate = lhs.lastLaunchedAt ?? .distantPast
            let rhsDate = rhs.lastLaunchedAt ?? .distantPast
            if lhsDate == rhsDate {
                result = lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName)
            } else {
                result = lhsDate < rhsDate ? .orderedAscending : .orderedDescending
            }
        case .installedDate:
            let lhsDate = lhs.installDate ?? lhs.contentModificationDate ?? .distantPast
            let rhsDate = rhs.installDate ?? rhs.contentModificationDate ?? .distantPast
            if lhsDate == rhsDate {
                result = lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName)
            } else {
                result = lhsDate < rhsDate ? .orderedAscending : .orderedDescending
            }
        case .addedDate:
            let lhsDate = lhs.addedAt ?? .distantPast
            let rhsDate = rhs.addedAt ?? .distantPast
            if lhsDate == rhsDate {
                result = lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName)
            } else {
                result = lhsDate < rhsDate ? .orderedAscending : .orderedDescending
            }
        case .path:
            result = lhs.launchPath.localizedCaseInsensitiveCompare(rhs.launchPath)
        }

        if result == .orderedSame {
            return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
        }

        switch direction {
        case .ascending:
            return result == .orderedAscending
        case .descending:
            return result == .orderedDescending
        }
    }

    private func updateHotCornerMonitor() {
        HotCornerMonitor.shared.update(
            openEnabled: hotCornerEnabled,
            openCorner: hotCorner,
            closeEnabled: hotCornerCloseEnabled,
            closeCorner: hotCornerClose,
            triggerDelay: hotCornerTriggerDelay
        )
        hotCornerSettingsDidChange?()
    }
}
