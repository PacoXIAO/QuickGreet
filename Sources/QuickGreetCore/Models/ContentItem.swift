import Foundation

public enum ContentSourceType: String, Codable, CaseIterable, Sendable {
    case news
    case holiday
    case todayInHistory
    case googleDoodle
    case localTemplate
    case genericFallback
}

public struct ContentItem: Identifiable, Equatable, Codable, Sendable {
    public var id: UUID
    public var title: String
    public var summary: String
    public var sourceName: String
    public var sourceURL: URL?
    public var topic: NewsTopic
    public var sourceType: ContentSourceType
    public var publishedAt: Date?
    public var fetchedAt: Date
    public var expiresAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        summary: String,
        sourceName: String,
        sourceURL: URL?,
        topic: NewsTopic,
        sourceType: ContentSourceType,
        publishedAt: Date?,
        fetchedAt: Date,
        expiresAt: Date
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.sourceName = sourceName
        self.sourceURL = sourceURL
        self.topic = topic
        self.sourceType = sourceType
        self.publishedAt = publishedAt
        self.fetchedAt = fetchedAt
        self.expiresAt = expiresAt
    }
}
