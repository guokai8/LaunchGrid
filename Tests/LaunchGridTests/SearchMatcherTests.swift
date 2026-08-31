import XCTest
@testable import LaunchGrid

final class SearchMatcherTests: XCTestCase {
    func testRanksSemanticAcronymFuzzyAndPinyinMatches() {
        let apps = [
            app(name: "Safari", bundleIdentifier: "com.apple.Safari"),
            app(name: "微信", bundleIdentifier: "com.tencent.xin"),
            app(name: "Microsoft PowerPoint", bundleIdentifier: "com.microsoft.Powerpoint"),
            app(name: "System Settings", bundleIdentifier: "com.apple.systempreferences")
        ]

        XCTAssertEqual(SearchMatcher.rankedApps(apps, query: "sf", includeHidden: true).first?.name, "Safari")
        XCTAssertEqual(SearchMatcher.rankedApps(apps, query: "wx", includeHidden: true).first?.name, "微信")
        XCTAssertEqual(SearchMatcher.rankedApps(apps, query: "ppt", includeHidden: true).first?.name, "Microsoft PowerPoint")
        XCTAssertEqual(SearchMatcher.rankedApps(apps, query: "ss", includeHidden: true).first?.name, "System Settings")
        XCTAssertEqual(SearchMatcher.rankedApps(apps, query: "systm", includeHidden: true).first?.name, "System Settings")
    }

    func testHiddenAppsAreExcludedUnlessRequested() {
        let hidden = app(name: "Hidden Tool", bundleIdentifier: "local.hidden.Tool", isHidden: true)
        let visible = app(name: "Visible Tool", bundleIdentifier: "local.visible.Tool")
        let apps = [hidden, visible]

        XCTAssertFalse(SearchMatcher.rankedApps(apps, query: "hidden", includeHidden: false).contains(hidden))
        XCTAssertEqual(SearchMatcher.rankedApps(apps, query: "hidden", includeHidden: true).first?.id, hidden.id)
    }

    func testRecentLaunchBreaksCloseSearchTie() {
        let recent = app(
            name: "Alpha Notes",
            bundleIdentifier: "local.alpha.recent",
            lastLaunchedAt: Date()
        )
        let stale = app(
            name: "Alpha Notebook",
            bundleIdentifier: "local.alpha.stale",
            lastLaunchedAt: Date(timeIntervalSinceNow: -90 * 86_400)
        )

        XCTAssertEqual(SearchMatcher.rankedApps([stale, recent], query: "alpha", includeHidden: true).first?.id, recent.id)
    }

    private func app(
        name: String,
        bundleIdentifier: String,
        isHidden: Bool = false,
        lastLaunchedAt: Date? = nil
    ) -> AppInfo {
        AppInfo(
            id: bundleIdentifier,
            name: name,
            customName: nil,
            bundleIdentifier: bundleIdentifier,
            path: "/Applications/\(name).app",
            category: nil,
            order: 0,
            isHidden: isHidden,
            lastLaunchedAt: lastLaunchedAt
        )
    }
}
