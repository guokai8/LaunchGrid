import Foundation

enum Diagnostics {
    static func runIfNeeded() {
        let arguments = CommandLine.arguments

        if let searchIndex = arguments.firstIndex(of: "--search-diagnostics"),
           arguments.indices.contains(searchIndex + 1) {
            searchDiagnostics(query: arguments[searchIndex + 1])
        }
        if arguments.contains("--search-self-test") {
            searchSelfTest()
        }

        guard arguments.contains("--scan-summary") else {
            if arguments.contains("--import-launchos-layout") {
                importLaunchOSLayout()
            }
            if arguments.contains("--settings-roundtrip") {
                verifySettingsRoundTrip()
            }
            return
        }

        let store = StateStore()
        var state = store.load()
        if state.migrateForCurrentVersion() {
            store.save(state)
        }
        let apps = AppScanner().scan()
        let visibleSample = apps.prefix(12).map { app in
            "- \(app.displayName) | \(app.bundleIdentifier ?? "no-bundle-id")"
        }

        print("LaunchGrid scan summary")
        print("Apps indexed: \(apps.count)")
        print("Grid: \(state.gridColumns)x\(state.gridRows)")
        print("Vertical scroll: \(state.usesVerticalScroll)")
        print("Full screen: \(state.launchesFullScreen)")
        print("Background: \(state.backgroundStyle.rawValue) \(state.backgroundTintOpacity)")
        print("Background blur: \(state.backgroundBlurStrength)")
        print("Icon style: \(state.iconStyle.rawValue)")
        print("Color scheme: \(state.colorSchemePreference.rawValue)")
        print("Hide names: \(state.hideNames)")
        print("Show hidden in search: \(state.showHiddenAppsInSearch)")
        print("Show menu bar icon: \(state.showMenuBarIcon)")
        print("Hide system Dock: \(state.hideSystemDock)")
        print("Return first page: \(state.returnToFirstPageOnOpen)")
        print("F4 shortcut: \(state.enableF4Shortcut)")
        print("Command-Option-Space shortcut: \(state.enableCommandOptionSpaceShortcut)")
        print("Trackpad gesture: \(state.enableTrackpadGesture) sensitivity \(state.trackpadGestureSensitivity)")
        print("Option uninstall: \(state.enableOptionUninstallMode)")
        print("Sort: \(state.sortMethod.rawValue) \(state.sortDirection.rawValue)")
        print("Folders: \(state.folders.count)")
        print("Folder placement: \(state.folderPlacement.rawValue)")
        print("Sort folder contents: \(state.sortsFolderContents)")
        print("Hot corner open: \(state.hotCornerEnabled ? state.hotCorner.title : "disabled")")
        print("Hot corner close: \(state.hotCornerCloseEnabled ? state.hotCornerClose.title : "disabled")")
        print("Hot corner delay: \(state.hotCornerTriggerDelay)")
        print("Display policy: \(state.displayPolicy.rawValue)")
        print("Pinned display: \(state.pinnedDisplayID.map(String.init) ?? "none")")
        print("Last used display: \(state.lastUsedDisplayID.map(String.init) ?? "none")")
        print("Auto-refresh icons: \(state.autoRefreshIcons)")
        print("Custom sources: \(state.customSourcePaths.count)")
        print("Custom apps: \(state.customAppPaths.count)")
        print("Sample:")
        visibleSample.forEach { print($0) }
        exit(0)
    }

    private static func importLaunchOSLayout() {
        let store = StateStore()
        var state = store.load()
        _ = state.migrateForCurrentVersion()
        let apps = AppScanner().scan()

        do {
            let imported = try LaunchOSLayoutImporter().importLayout(knownApps: apps)
            let knownIDs = Set(apps.map(\.id))
            let importedFolderedIDs = Set(imported.folders.flatMap(\.appIDs))
            let importedTopLevelIDs = Set(imported.orderedIDs)
            let remainingIDs = apps
                .map(\.id)
                .filter { !importedTopLevelIDs.contains($0) && !importedFolderedIDs.contains($0) }

            state.folders = imported.folders
            state.hiddenIDs = imported.hiddenIDs.intersection(knownIDs)
            state.customNames.merge(imported.customNames) { _, importedName in importedName }
            state.orderedIDs = imported.orderedIDs + remainingIDs
            state.usesVerticalScroll = false
            if state.gridRows < 5 {
                state.gridRows = 5
            }
            state.interactionModelVersion = LaunchGridState.currentInteractionModelVersion
            store.save(state)

            print("Imported LaunchOS layout")
            print("Known apps: \(apps.count)")
            print("Top-level items: \(imported.orderedIDs.count)")
            print("Folders: \(imported.folders.count)")
            print("Hidden apps: \(state.hiddenIDs.count)")
            exit(0)
        } catch {
            print("LaunchOS import failed: \(error.localizedDescription)")
            exit(1)
        }
    }

    private static func verifySettingsRoundTrip() {
        let store = StateStore()
        let original = store.load()
        var testState = original
        _ = testState.migrateForCurrentVersion()

        testState.gridColumns = 10
        testState.gridRows = 6
        testState.usesVerticalScroll = true
        testState.launchesFullScreen = true
        testState.backgroundStyle = .darkGlass
        testState.backgroundTintOpacity = 0.31
        testState.backgroundBlurStrength = 0.62
        testState.iconStyle = .colorTiles
        testState.colorSchemePreference = .dark
        testState.hotCornerEnabled = true
        testState.hotCorner = .bottomLeft
        testState.hotCornerCloseEnabled = true
        testState.hotCornerClose = .topRight
        testState.hotCornerTriggerDelay = 0.48
        testState.displayPolicy = .lastUsedScreen
        testState.pinnedDisplayID = 123
        testState.lastUsedDisplayID = 456
        testState.hideNames = true
        testState.showHiddenAppsInSearch = true
        testState.showMenuBarIcon = false
        testState.hideSystemDock = true
        testState.returnToFirstPageOnOpen = true
        testState.enableF4Shortcut = false
        testState.enableCommandOptionSpaceShortcut = false
        testState.enableTrackpadGesture = true
        testState.trackpadGestureSensitivity = 0.42
        testState.enableOptionUninstallMode = false
        testState.customAppPaths = ["/tmp/LaunchGridTest.app"]
        testState.sortMethod = .addedDate
        testState.sortDirection = .descending
        testState.folderPlacement = .afterApps
        testState.sortsFolderContents = true
        testState.autoRefreshIcons = false
        testState.interactionModelVersion = LaunchGridState.currentInteractionModelVersion

        store.save(testState)
        let loaded = store.load()
        store.save(original)

        var unreachableState = loaded
        unreachableState.showMenuBarIcon = false
        unreachableState.enableF4Shortcut = false
        unreachableState.enableCommandOptionSpaceShortcut = false
        unreachableState.enableTrackpadGesture = false
        unreachableState.hotCornerEnabled = false
        unreachableState.hotCornerCloseEnabled = false
        unreachableState.interactionModelVersion = LaunchGridState.currentInteractionModelVersion
        let didRepairEntryPoint = unreachableState.migrateForCurrentVersion()

        let checks: [(String, Bool)] = [
            ("grid", loaded.gridColumns == 10 && loaded.gridRows == 6),
            ("browsing", loaded.usesVerticalScroll),
            ("displayMode", loaded.launchesFullScreen),
            ("background", loaded.backgroundStyle == .darkGlass && abs(loaded.backgroundTintOpacity - 0.31) < 0.001),
            ("appearance", abs(loaded.backgroundBlurStrength - 0.62) < 0.001 && loaded.iconStyle == .colorTiles && loaded.colorSchemePreference == .dark),
            ("hotCorner", loaded.hotCornerEnabled && loaded.hotCorner == .bottomLeft && loaded.hotCornerCloseEnabled && loaded.hotCornerClose == .topRight && abs(loaded.hotCornerTriggerDelay - 0.48) < 0.001),
            ("displayPolicy", loaded.displayPolicy == .lastUsedScreen && loaded.pinnedDisplayID == 123 && loaded.lastUsedDisplayID == 456),
            ("visibility", loaded.hideNames && loaded.showHiddenAppsInSearch),
            ("dock", loaded.hideSystemDock),
            ("menuBar", !loaded.showMenuBarIcon),
            ("reopen", loaded.returnToFirstPageOnOpen),
            ("hotkeys", !loaded.enableF4Shortcut && !loaded.enableCommandOptionSpaceShortcut),
            ("gesture", loaded.enableTrackpadGesture && abs(loaded.trackpadGestureSensitivity - 0.42) < 0.001),
            ("uninstallMode", !loaded.enableOptionUninstallMode),
            ("customApps", loaded.customAppPaths == ["/tmp/LaunchGridTest.app"]),
            ("reorganize", loaded.sortMethod == .addedDate && loaded.sortDirection == .descending && loaded.folderPlacement == .afterApps && loaded.sortsFolderContents),
            ("autoRefreshIcons", !loaded.autoRefreshIcons),
            ("entryPointRepair", didRepairEntryPoint && unreachableState.showMenuBarIcon)
        ]

        let failures = checks.filter { !$0.1 }.map(\.0)
        if failures.isEmpty {
            print("Settings round-trip passed")
            print("Verified \(checks.count) settings and restored the original state")
            exit(0)
        }

        print("Settings round-trip failed: \(failures.joined(separator: ", "))")
        exit(1)
    }

    private static func searchDiagnostics(query: String) {
        let store = StateStore()
        var state = store.load()
        _ = state.migrateForCurrentVersion()
        let apps = AppScanner().scan().map { app in
            var updated = app
            updated.customName = state.customNames[app.id]
            updated.isHidden = state.hiddenIDs.contains(app.id)
            updated.lastLaunchedAt = state.lastLaunchDates[app.id]
            updated.addedAt = state.appAddedDates[app.id]
            return updated
        }
        let results = apps
            .compactMap { app -> (AppInfo, Double)? in
                guard let score = SearchMatcher.score(app: app, query: query) else {
                    return nil
                }
                return (app, score)
            }
            .sorted { lhs, rhs in
                if abs(lhs.1 - rhs.1) > 0.001 {
                    return lhs.1 > rhs.1
                }
                return lhs.0.displayName.localizedCaseInsensitiveCompare(rhs.0.displayName) == .orderedAscending
            }
            .prefix(12)

        print("LaunchGrid search diagnostics")
        print("Query: \(query)")
        for (app, score) in results {
            print(String(format: "%.1f | %@ | %@", score, app.displayName, app.bundleIdentifier ?? app.launchPath))
        }
        exit(0)
    }

    private static func searchSelfTest() {
        let apps = [
            diagnosticApp(name: "Safari", bundleIdentifier: "com.apple.Safari"),
            diagnosticApp(name: "微信", bundleIdentifier: "com.tencent.xin"),
            diagnosticApp(name: "Microsoft PowerPoint", bundleIdentifier: "com.microsoft.Powerpoint"),
            diagnosticApp(name: "System Settings", bundleIdentifier: "com.apple.systempreferences")
        ]
        let checks: [(String, String)] = [
            ("sf", "Safari"),
            ("wx", "微信"),
            ("ppt", "Microsoft PowerPoint"),
            ("pp", "Microsoft PowerPoint"),
            ("ss", "System Settings"),
            ("systm", "System Settings")
        ]
        let failures = checks.compactMap { query, expectedName -> String? in
            let first = SearchMatcher.rankedApps(apps, query: query, includeHidden: true).first?.name
            return first == expectedName ? nil : "\(query) expected \(expectedName), got \(first ?? "nil")"
        }

        if failures.isEmpty {
            print("Search self-test passed")
            print("Verified fuzzy, acronym, semantic alias, and pinyin initials")
            exit(0)
        }

        print("Search self-test failed")
        failures.forEach { print("- \($0)") }
        exit(1)
    }

    private static func diagnosticApp(name: String, bundleIdentifier: String) -> AppInfo {
        AppInfo(
            id: bundleIdentifier,
            name: name,
            customName: nil,
            bundleIdentifier: bundleIdentifier,
            path: "/Applications/\(name).app",
            category: nil,
            order: 0,
            isHidden: false,
            lastLaunchedAt: nil
        )
    }
}
