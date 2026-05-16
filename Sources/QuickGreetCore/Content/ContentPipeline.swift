import Foundation

public struct ContentPipeline: Sendable {
    private let filter: SensitiveTopicFilter
    private let ranker: ContentRanker

    public init(filter: SensitiveTopicFilter, ranker: ContentRanker) {
        self.filter = filter
        self.ranker = ranker
    }

    public func prepare(_ items: [ContentItem], tags: [String], now: Date) -> [ContentItem] {
        let liveItems = items.filter { $0.expiresAt > now }
        let safeItems = filter.filter(liveItems)
        return ranker.rank(safeItems, forTags: tags, now: now)
    }
}
