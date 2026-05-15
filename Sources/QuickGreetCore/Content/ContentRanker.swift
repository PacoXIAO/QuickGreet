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
            partial + (text.contains(tag.lowercased()) ? 5.0 : 0.0)
        }
        let topicScore: Double = switch item.topic {
        case .ai: 4
        case .technology: 3
        case .medicalHealth: 4
        case .generalFallback: 1
        }
        let age = now.timeIntervalSince(item.publishedAt ?? item.fetchedAt)
        let freshness = max(0, 3 - age / (60 * 60 * 24))
        return tagScore + topicScore + freshness
    }
}
