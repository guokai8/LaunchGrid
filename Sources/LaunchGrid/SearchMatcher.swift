import Foundation

struct SearchMatch {
    let app: AppInfo
    let score: Double
}

enum SearchMatcher {
    private struct Variant {
        let text: String
        let weight: Double
    }

    static func rankedApps(_ apps: [AppInfo], query: String, includeHidden: Bool) -> [AppInfo] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return apps
                .filter { includeHidden || !$0.isHidden }
                .sorted(by: defaultAppSort)
        }

        let matches = apps
            .filter { includeHidden || !$0.isHidden }
            .compactMap { app -> SearchMatch? in
                guard let score = score(app: app, query: trimmed) else {
                    return nil
                }
                return SearchMatch(app: app, score: score)
            }

        return matches
            .sorted { lhs, rhs in
                if abs(lhs.score - rhs.score) > 0.001 {
                    return lhs.score > rhs.score
                }
                return defaultAppSort(lhs.app, rhs.app)
            }
            .map(\.app)
    }

    static func score(app: AppInfo, query: String) -> Double? {
        let normalizedQuery = normalize(query)
        guard !normalizedQuery.isEmpty else {
            return nil
        }

        let queryForms = Set([
            normalizedQuery,
            transliterateToLatin(query)
        ].filter { !$0.isEmpty })

        var bestScore: Double = 0
        for variant in variants(for: app) {
            for queryForm in queryForms {
                bestScore = max(bestScore, score(variant: variant, query: queryForm))
            }
        }

        guard bestScore >= 28 else {
            return nil
        }

        let launchBoost = recencyBoost(app.lastLaunchedAt, halfLifeDays: 14, maximum: 8)
        let installBoost = recencyBoost(app.installDate, halfLifeDays: 90, maximum: 2)
        let aliasBoost = app.isAlias ? -1.5 : 0
        return bestScore + launchBoost + installBoost + aliasBoost
    }

    private static func variants(for app: AppInfo) -> [Variant] {
        let name = app.name
        let displayName = app.displayName
        let fileName = URL(fileURLWithPath: app.launchPath).deletingPathExtension().lastPathComponent
        let bundleIdentifier = app.bundleIdentifier ?? ""
        let category = app.category ?? ""

        var rawVariants: [(String, Double)] = [
            (displayName, 112),
            (name, 100),
            (app.customName ?? "", 118),
            (fileName, 94),
            (bundleIdentifier.replacingOccurrences(of: ".", with: " "), 82),
            (bundleIdentifier, 68),
            (category.replacingOccurrences(of: "public.app-category.", with: ""), 40),
            (initials(from: displayName), 92),
            (initials(from: name), 86),
            (initials(from: bundleIdentifier.replacingOccurrences(of: ".", with: " ")), 76),
            (camelAcronym(from: displayName), 86),
            (camelAcronym(from: bundleIdentifier), 70),
            (consonantSkeleton(from: displayName), 82),
            (consonantSkeleton(from: name), 76),
            (transliterateToLatin(displayName), 82),
            (transliterateToLatin(name), 76),
            (initials(from: transliterateToLatin(displayName)), 96),
            (initials(from: transliterateToLatin(name)), 88),
            (consonantSkeleton(from: transliterateToLatin(displayName)), 86),
            (consonantSkeleton(from: transliterateToLatin(name)), 80)
        ]
        rawVariants.append(contentsOf: semanticAliases(for: app).map { ($0, 104.0) })

        var weightedByText: [String: Double] = [:]
        for (text, weight) in rawVariants {
            let normalized = normalize(text)
            guard !normalized.isEmpty else {
                continue
            }
            weightedByText[normalized] = max(weightedByText[normalized] ?? 0, weight)
        }

        return weightedByText.map { Variant(text: $0.key, weight: $0.value) }
    }

    private static func score(variant: Variant, query: String) -> Double {
        let candidate = variant.text
        guard !candidate.isEmpty, !query.isEmpty else {
            return 0
        }

        if candidate == query {
            return variant.weight + 130
        }
        if candidate.hasPrefix(query) {
            return variant.weight + 112 - lengthPenalty(candidate: candidate, query: query)
        }

        let words = tokens(candidate)
        if words.contains(query) {
            return variant.weight + 104
        }
        if words.contains(where: { $0.hasPrefix(query) }) {
            return variant.weight + 92
        }

        guard query.count >= 3 else {
            return 0
        }

        if let range = candidate.range(of: query) {
            let distance = candidate.distance(from: candidate.startIndex, to: range.lowerBound)
            return variant.weight + 68 - min(Double(distance) * 1.2, 26)
        }

        if query.count >= 4, let subsequence = subsequenceScore(candidate: candidate, query: query) {
            return variant.weight + subsequence
        }

        if query.count >= 4, let edit = editDistanceScore(candidate: candidate, query: query, words: words) {
            return variant.weight + edit
        }

        return 0
    }

    private static func subsequenceScore(candidate: String, query: String) -> Double? {
        let candidateChars = Array(candidate)
        let queryChars = Array(query)
        guard !candidateChars.isEmpty, !queryChars.isEmpty, queryChars.count <= candidateChars.count else {
            return nil
        }

        var queryIndex = 0
        var firstMatch: Int?
        var lastMatch = 0
        var gaps = 0

        for (candidateIndex, char) in candidateChars.enumerated() where queryIndex < queryChars.count {
            if char == queryChars[queryIndex] {
                if let firstMatch {
                    gaps += max(candidateIndex - lastMatch - 1, 0)
                    _ = firstMatch
                } else {
                    firstMatch = candidateIndex
                }
                lastMatch = candidateIndex
                queryIndex += 1
            }
        }

        guard queryIndex == queryChars.count else {
            return nil
        }

        let startPenalty = Double(firstMatch ?? 0) * 0.95
        let gapPenalty = Double(gaps) * 1.8
        let density = Double(queryChars.count) / Double(max(lastMatch - (firstMatch ?? 0) + 1, 1))
        return max(30 + density * 30 - startPenalty - gapPenalty, 18)
    }

    private static func editDistanceScore(candidate: String, query: String, words: [String]) -> Double? {
        let candidates = ([candidate] + words).filter { abs($0.count - query.count) <= 2 }
        let allowedDistance = query.count <= 4 ? 1 : 2
        var best: Int?

        for value in candidates {
            let distance = levenshteinDistance(value, query, cap: allowedDistance + 1)
            if distance <= allowedDistance {
                best = min(best ?? distance, distance)
            }
        }

        guard let best else {
            return nil
        }
        return 60 - Double(best) * 16
    }

    private static func recencyBoost(_ date: Date?, halfLifeDays: Double, maximum: Double) -> Double {
        guard let date else {
            return 0
        }
        let ageDays = max(Date().timeIntervalSince(date) / 86_400, 0)
        return maximum * pow(0.5, ageDays / max(halfLifeDays, 1))
    }

    private static func lengthPenalty(candidate: String, query: String) -> Double {
        Double(max(candidate.count - query.count, 0)) * 0.32
    }

    private static func normalize(_ value: String) -> String {
        value
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
            .lowercased()
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: ".", with: " ")
            .replacingOccurrences(of: "/", with: " ")
            .split { $0.isWhitespace || $0.isNewline }
            .joined(separator: " ")
    }

    private static func tokens(_ value: String) -> [String] {
        normalize(value).split { character in
            !(character.isLetter || character.isNumber)
        }.map(String.init)
    }

    private static func initials(from value: String) -> String {
        tokens(value).compactMap(\.first).map(String.init).joined()
    }

    private static func camelAcronym(from value: String) -> String {
        let scalars = value.unicodeScalars.filter {
            CharacterSet.uppercaseLetters.contains($0) || CharacterSet.decimalDigits.contains($0)
        }
        return normalize(String(scalars.map(Character.init)))
    }

    private static func consonantSkeleton(from value: String) -> String {
        tokens(value).map { token in
            guard let first = token.first else {
                return ""
            }
            let tail = token.dropFirst().filter { !"aeiou".contains($0) }
            return String(first) + String(tail)
        }
        .joined(separator: " ")
    }

    private static func semanticAliases(for app: AppInfo) -> [String] {
        let text = normalize([
            app.displayName,
            app.name,
            app.bundleIdentifier ?? "",
            URL(fileURLWithPath: app.launchPath).deletingPathExtension().lastPathComponent
        ].joined(separator: " "))

        var aliases: [String] = []
        func add(_ values: String...) {
            aliases.append(contentsOf: values)
        }

        if text.contains("powerpoint") {
            add("pp", "ppt", "pptx", "slides", "presentation")
        }
        if text.contains("excel") {
            add("xl", "xls", "xlsx", "spreadsheet")
        }
        if text.contains("word") {
            add("wd", "doc", "docx", "document")
        }
        if text.contains("safari") {
            add("sf", "browser", "web")
        }
        if text.contains("terminal") {
            add("term", "shell", "cli")
        }
        if text.contains("system settings") || text.contains("systempreferences") {
            add("settings", "preferences", "prefs", "ss")
        }
        if text.contains("activity monitor") {
            add("cpu", "memory", "process")
        }
        if text.contains("calendar") {
            add("cal")
        }
        if text.contains("messages") {
            add("sms", "imessage")
        }
        return aliases
    }

    private static func transliterateToLatin(_ value: String) -> String {
        guard value.contains(where: { $0.unicodeScalars.contains { $0.value > 127 } }) else {
            return normalize(value)
        }

        let mutable = NSMutableString(string: value)
        CFStringTransform(mutable, nil, kCFStringTransformToLatin, false)
        CFStringTransform(mutable, nil, kCFStringTransformStripCombiningMarks, false)
        return normalize(mutable as String)
    }

    private static func levenshteinDistance(_ lhs: String, _ rhs: String, cap: Int) -> Int {
        let left = Array(lhs)
        let right = Array(rhs)
        guard !left.isEmpty else {
            return right.count
        }
        guard !right.isEmpty else {
            return left.count
        }

        var previous = Array(0...right.count)
        var current = Array(repeating: 0, count: right.count + 1)

        for (leftIndex, leftChar) in left.enumerated() {
            current[0] = leftIndex + 1
            var rowMinimum = current[0]
            for (rightIndex, rightChar) in right.enumerated() {
                let cost = leftChar == rightChar ? 0 : 1
                current[rightIndex + 1] = min(
                    previous[rightIndex + 1] + 1,
                    current[rightIndex] + 1,
                    previous[rightIndex] + cost
                )
                rowMinimum = min(rowMinimum, current[rightIndex + 1])
            }
            if rowMinimum > cap {
                return cap
            }
            previous = current
        }

        return previous[right.count]
    }

    private static func defaultAppSort(_ lhs: AppInfo, _ rhs: AppInfo) -> Bool {
        if lhs.order != rhs.order {
            return lhs.order < rhs.order
        }
        return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
    }
}
