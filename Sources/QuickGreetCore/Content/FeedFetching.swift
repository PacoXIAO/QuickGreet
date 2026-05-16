import Foundation

public protocol FeedFetching: Sendable {
    func fetch(source: NewsSource, fetchedAt: Date) async throws -> [ContentItem]
}

public struct URLSessionFeedFetcher: FeedFetching {
    private let parser: RSSFeedParser

    public init(parser: RSSFeedParser = RSSFeedParser()) {
        self.parser = parser
    }

    public func fetch(source: NewsSource, fetchedAt: Date = Date()) async throws -> [ContentItem] {
        let (data, _) = try await URLSession.shared.data(from: source.url)
        return try parser.parse(
            data,
            sourceName: source.name,
            topic: source.topic,
            fetchedAt: fetchedAt
        )
    }
}
