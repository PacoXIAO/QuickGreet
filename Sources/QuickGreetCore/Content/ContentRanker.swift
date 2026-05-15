import Foundation

public struct ContentRanker: Sendable {
    public init() {}

    public func rank(_ items: [ContentItem], forTags tags: [String], now: Date) -> [ContentItem] {
        items.sorted { lhs, rhs in
            score(lhs, tags: tags, now: now) > score(rhs, tags: tags, now: now)
        }
    }

    private func score(_ item: ContentItem, tags: [String], now: Date) -> Double {
        let text = "\(item.title) \(item.summary)".lowercased()
        let tagScore = tags.reduce(0.0) { partial, tag in
            partial + (matches(tag: tag, in: text) ? 5.0 : 0.0)
        }
        let topicScore: Double = switch item.topic {
        case .ai: 4
        case .technology: 3
        case .medicalHealth: 4
        case .generalFallback: 1
        }
        let age = max(0, now.timeIntervalSince(item.publishedAt ?? item.fetchedAt))
        let freshness = max(0, 3 - age / (60 * 60 * 24))
        return tagScore + topicScore + freshness
    }

    private func matches(tag: String, in text: String) -> Bool {
        let normalizedTag = tag.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalizedTag.isEmpty else {
            return false
        }

        guard isLatinAlphanumeric(normalizedTag) else {
            return text.contains(normalizedTag)
        }

        let pattern = "(?<![A-Za-z0-9])\(NSRegularExpression.escapedPattern(for: normalizedTag))(?![A-Za-z0-9])"
        return text.range(of: pattern, options: .regularExpression) != nil
    }

    private func isLatinAlphanumeric(_ value: String) -> Bool {
        value.unicodeScalars.allSatisfy { scalar in
            (65...90).contains(scalar.value)
                || (97...122).contains(scalar.value)
                || (48...57).contains(scalar.value)
        }
    }
}
