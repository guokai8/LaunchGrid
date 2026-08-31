import AppKit
import Foundation

struct AppScanner {
    func scan(extraRoots: [URL] = [], extraApps: [URL] = []) -> [AppInfo] {
        let roots = applicationRoots() + extraRoots
        var appsByID: [String: AppInfo] = [:]

        for sourceURL in extraApps where FileManager.default.fileExists(atPath: sourceURL.path) {
            guard let candidate = resolveApplicationURL(from: sourceURL),
                  let appInfo = makeAppInfo(
                    sourceURL: sourceURL,
                    resolvedURL: candidate.url,
                    isAlias: candidate.isAlias,
                    order: appsByID.count
                  ) else {
                continue
            }
            add(appInfo, to: &appsByID)
        }

        for root in roots where FileManager.default.fileExists(atPath: root.path) {
            let foundApps = scanRoot(root)
            for candidate in foundApps {
                guard let appInfo = makeAppInfo(
                    sourceURL: candidate.sourceURL,
                    resolvedURL: candidate.resolvedURL,
                    isAlias: candidate.isAlias,
                    order: appsByID.count
                ) else {
                    continue
                }
                add(appInfo, to: &appsByID)
            }
        }

        return appsByID.values.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        .enumerated()
        .map { index, app in
            var updated = app
            updated.order = index
            return updated
        }
    }

    private func applicationRoots() -> [URL] {
        [
            URL(fileURLWithPath: "/Applications", isDirectory: true),
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications"),
            URL(fileURLWithPath: "/System/Applications", isDirectory: true),
            URL(fileURLWithPath: "/System/Volumes/Preboot/Cryptexes/App/System/Applications", isDirectory: true)
        ]
    }

    private struct ResolvedApplication {
        let url: URL
        let isAlias: Bool
    }

    private struct AppCandidate {
        let sourceURL: URL
        let resolvedURL: URL
        let isAlias: Bool
    }

    private func scanRoot(_ root: URL) -> [AppCandidate] {
        var apps: [AppCandidate] = []
        if let directChildren = try? FileManager.default.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: [.isAliasFileKey, .isSymbolicLinkKey],
            options: [.skipsHiddenFiles]
        ) {
            for url in directChildren {
                guard let resolved = resolveApplicationURL(from: url) else {
                    continue
                }
                apps.append(AppCandidate(sourceURL: url, resolvedURL: resolved.url, isAlias: resolved.isAlias))
            }
        }

        guard let enumerator = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey, .isAliasFileKey, .isSymbolicLinkKey],
            options: [.skipsHiddenFiles]
        ) else {
            return apps
        }

        for case let url as URL in enumerator {
            guard let resolved = resolveApplicationURL(from: url) else {
                continue
            }
            apps.append(AppCandidate(sourceURL: url, resolvedURL: resolved.url, isAlias: resolved.isAlias))
            enumerator.skipDescendants()
        }
        return apps
    }

    private func resolveApplicationURL(from sourceURL: URL) -> ResolvedApplication? {
        if sourceURL.pathExtension == "app" {
            let resolvedURL = sourceURL.resolvingSymlinksInPath()
            return ResolvedApplication(
                url: resolvedURL.pathExtension == "app" ? resolvedURL : sourceURL,
                isAlias: resolvedURL.path != sourceURL.path
            )
        }

        let values = try? sourceURL.resourceValues(forKeys: [.isAliasFileKey, .isSymbolicLinkKey])
        if values?.isAliasFile == true,
           let resolvedURL = try? URL(resolvingAliasFileAt: sourceURL, options: []),
           resolvedURL.pathExtension == "app" {
            return ResolvedApplication(url: resolvedURL, isAlias: true)
        }

        if values?.isSymbolicLink == true {
            let resolvedURL = sourceURL.resolvingSymlinksInPath()
            if resolvedURL.pathExtension == "app" {
                return ResolvedApplication(url: resolvedURL, isAlias: true)
            }
        }

        return nil
    }

    private func makeAppInfo(sourceURL: URL, resolvedURL: URL, isAlias: Bool, order: Int) -> AppInfo? {
        guard let bundle = Bundle(url: resolvedURL) else {
            return nil
        }

        let info = bundle.infoDictionary ?? [:]
        let localizedInfo = bundle.localizedInfoDictionary ?? [:]
        let displayName = localizedInfo["CFBundleDisplayName"] as? String
            ?? info["CFBundleDisplayName"] as? String
            ?? localizedInfo["CFBundleName"] as? String
            ?? info["CFBundleName"] as? String
            ?? resolvedURL.deletingPathExtension().lastPathComponent

        let bundleIdentifier = bundle.bundleIdentifier
        let category = info["LSApplicationCategoryType"] as? String
        let id = AppInfo.stableID(bundleIdentifier: bundleIdentifier, path: resolvedURL.path)
        let sourceValues = try? sourceURL.resourceValues(forKeys: [.creationDateKey, .contentModificationDateKey])
        let bundleValues = try? resolvedURL.resourceValues(forKeys: [.creationDateKey, .contentModificationDateKey])

        return AppInfo(
            id: id,
            name: displayName,
            customName: nil,
            bundleIdentifier: bundleIdentifier,
            path: sourceURL.path,
            resolvedPath: isAlias ? resolvedURL.path : nil,
            category: category,
            order: order,
            isHidden: false,
            isAlias: isAlias,
            lastLaunchedAt: nil,
            addedAt: nil,
            installDate: sourceValues?.creationDate ?? bundleValues?.creationDate,
            contentModificationDate: sourceValues?.contentModificationDate ?? bundleValues?.contentModificationDate
        )
    }

    private func add(_ candidate: AppInfo, to appsByID: inout [String: AppInfo]) {
        guard let existing = appsByID[candidate.id] else {
            appsByID[candidate.id] = candidate
            return
        }

        if duplicateRank(candidate) > duplicateRank(existing) {
            appsByID[candidate.id] = candidate
        }
    }

    private func duplicateRank(_ app: AppInfo) -> Int {
        var score = 0
        let path = app.launchPath
        if !app.isAlias {
            score += 20
        }
        if path.hasPrefix(FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications").path) {
            score += 16
        }
        if path.hasPrefix("/Applications") {
            score += 14
        }
        if path.hasPrefix("/System/Applications") {
            score += 7
        }
        if path.localizedCaseInsensitiveContains("/Setapp/") {
            score += 3
        }
        score -= min(path.count / 18, 8)
        return score
    }
}
