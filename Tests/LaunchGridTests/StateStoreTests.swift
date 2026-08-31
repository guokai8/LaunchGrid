import XCTest
@testable import LaunchGrid

final class StateStoreTests: XCTestCase {
    func testStateStoreRoundTripsStateAndCachedAppsInInjectedDirectory() throws {
        let root = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let store = StateStore(supportURL: root)
        var state = LaunchGridState.empty
        state.gridColumns = 9
        state.gridRows = 6
        state.hotCornerEnabled = true
        state.hotCorner = .topRight
        state.hotCornerTriggerDelay = 0
        state.folders = [
            LaunchFolder(id: "folder:test", name: "Work", appIDs: ["a", "b"])
        ]

        store.save(state)
        let loaded = store.load()

        XCTAssertEqual(loaded.gridColumns, 9)
        XCTAssertEqual(loaded.gridRows, 6)
        XCTAssertTrue(loaded.hotCornerEnabled)
        XCTAssertEqual(loaded.hotCorner, .topRight)
        XCTAssertEqual(loaded.hotCornerTriggerDelay, 0)
        XCTAssertEqual(loaded.folders.first?.appIDs, ["a", "b"])

        let cachedApps = [
            app(id: "local.test.App", name: "Test App")
        ]
        store.saveCachedApps(cachedApps)
        XCTAssertEqual(store.loadCachedApps(), cachedApps)
    }

    func testStateMigrationNormalizesCurrentConstraints() {
        var state = LaunchGridState.empty
        state.gridColumns = 99
        state.gridRows = 1
        state.backgroundTintOpacity = 2
        state.backgroundBlurStrength = 0
        state.hotCornerTriggerDelay = -1
        state.trackpadGestureSensitivity = 9
        state.showMenuBarIcon = false
        state.enableF4Shortcut = false
        state.enableCommandOptionSpaceShortcut = false
        state.enableTrackpadGesture = false
        state.hotCornerEnabled = false
        state.hotCornerCloseEnabled = false
        state.folders = [
            LaunchFolder(id: "folder:empty", name: "Empty", appIDs: []),
            LaunchFolder(id: "folder:dupes", name: "Dupes", appIDs: ["a", "a", "b"])
        ]

        XCTAssertTrue(state.migrateForCurrentVersion())

        XCTAssertEqual(state.gridColumns, 10)
        XCTAssertEqual(state.gridRows, 3)
        XCTAssertEqual(state.backgroundTintOpacity, 0.45)
        XCTAssertEqual(state.backgroundBlurStrength, 0.30)
        XCTAssertEqual(state.hotCornerTriggerDelay, 0)
        XCTAssertEqual(state.trackpadGestureSensitivity, 0.70)
        XCTAssertTrue(state.showMenuBarIcon)
        XCTAssertEqual(state.folders.map(\.id), ["folder:dupes"])
        XCTAssertEqual(state.folders.first?.appIDs, ["a", "b"])
    }

    func testStateMigrationKeepsMenuBarHiddenWhenAnotherEntryPointExists() {
        var state = LaunchGridState.empty
        state.showMenuBarIcon = false
        state.enableF4Shortcut = false
        state.enableCommandOptionSpaceShortcut = true
        state.enableTrackpadGesture = false
        state.hotCornerEnabled = false
        state.hotCornerCloseEnabled = false
        state.interactionModelVersion = LaunchGridState.currentInteractionModelVersion

        XCTAssertFalse(state.migrateForCurrentVersion())
        XCTAssertFalse(state.showMenuBarIcon)
    }

    func testBackupManagerRoundTripsCurrentStateEnvelope() throws {
        let root = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)

        var state = LaunchGridState.empty
        state.customNames = ["local.test.App": "Renamed"]
        state.hotCornerTriggerDelay = 0.04

        let backupURL = root.appendingPathComponent("layout.launchgrid")
        let manager = LaunchGridBackupManager()
        try manager.export(state: state, to: backupURL)
        let imported = try manager.importBackup(from: backupURL)

        XCTAssertEqual(imported.customNames["local.test.App"], "Renamed")
        XCTAssertEqual(imported.hotCornerTriggerDelay, 0.04)
    }

    private func temporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("LaunchGridTests-\(UUID().uuidString)", isDirectory: true)
    }

    private func app(id: String, name: String) -> AppInfo {
        AppInfo(
            id: id,
            name: name,
            customName: nil,
            bundleIdentifier: id,
            path: "/Applications/\(name).app",
            category: nil,
            order: 0,
            isHidden: false,
            lastLaunchedAt: nil
        )
    }
}
