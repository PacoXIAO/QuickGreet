import Foundation
import SwiftData

@Model
public final class StoredContact {
    @Attribute(.unique) public var id: UUID
    public var fullName: String
    public var surname: String
    public var category: String
    public var tags: [String]
    public var weight: Int
    public var languageCode: String
    public var notes: String
    public var isEnabled: Bool
    public var createdAt: Date
    public var updatedAt: Date

    public init(contact: Contact) {
        self.id = contact.id
        self.fullName = contact.fullName
        self.surname = contact.surname
        self.category = contact.category
        self.tags = contact.tags
        self.weight = contact.weight
        self.languageCode = contact.languageCode
        self.notes = contact.notes
        self.isEnabled = contact.isEnabled
        self.createdAt = contact.createdAt
        self.updatedAt = contact.updatedAt
    }

    public var contact: Contact {
        Contact(
            id: id,
            fullName: fullName,
            surname: surname,
            category: category,
            tags: tags,
            weight: weight,
            languageCode: languageCode,
            notes: notes,
            isEnabled: isEnabled,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

@Model
public final class StoredInteractionLog {
    @Attribute(.unique) public var id: UUID
    public var contactID: UUID
    public var actionRawValue: String
    public var timestamp: Date
    public var includedLink: Bool
    public var contentSourceTypeRawValue: String

    public init(log: InteractionLog) {
        self.id = log.id
        self.contactID = log.contactID
        self.actionRawValue = log.action.rawValue
        self.timestamp = log.timestamp
        self.includedLink = log.includedLink
        self.contentSourceTypeRawValue = log.contentSourceType.rawValue
    }

    public var log: InteractionLog {
        InteractionLog(
            id: id,
            contactID: contactID,
            action: InteractionAction(rawValue: actionRawValue) ?? .shown,
            timestamp: timestamp,
            includedLink: includedLink,
            contentSourceType: ContentSourceType(rawValue: contentSourceTypeRawValue) ?? .genericFallback
        )
    }
}

@Model
public final class StoredNewsSource {
    @Attribute(.unique) public var id: UUID
    public var name: String
    public var urlString: String
    public var topicRawValue: String
    public var isEnabled: Bool
    public var createdAt: Date
    public var updatedAt: Date

    public init(source: NewsSource) {
        self.id = source.id
        self.name = source.name
        self.urlString = source.url.absoluteString
        self.topicRawValue = source.topic.rawValue
        self.isEnabled = source.isEnabled
        self.createdAt = source.createdAt
        self.updatedAt = source.updatedAt
    }

    public var source: NewsSource? {
        guard let url = URL(string: urlString) else { return nil }
        return NewsSource(
            id: id,
            name: name,
            url: url,
            topic: NewsTopic(rawValue: topicRawValue) ?? .generalFallback,
            isEnabled: isEnabled,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

@Model
public final class StoredContentItem {
    @Attribute(.unique) public var id: UUID
    public var title: String
    public var summary: String
    public var sourceName: String
    public var sourceURLString: String?
    public var topicRawValue: String
    public var sourceTypeRawValue: String
    public var publishedAt: Date?
    public var fetchedAt: Date
    public var expiresAt: Date

    public init(item: ContentItem) {
        self.id = item.id
        self.title = item.title
        self.summary = item.summary
        self.sourceName = item.sourceName
        self.sourceURLString = item.sourceURL?.absoluteString
        self.topicRawValue = item.topic.rawValue
        self.sourceTypeRawValue = item.sourceType.rawValue
        self.publishedAt = item.publishedAt
        self.fetchedAt = item.fetchedAt
        self.expiresAt = item.expiresAt
    }

    public var item: ContentItem {
        ContentItem(
            id: id,
            title: title,
            summary: summary,
            sourceName: sourceName,
            sourceURL: sourceURLString.flatMap(URL.init(string:)),
            topic: NewsTopic(rawValue: topicRawValue) ?? .generalFallback,
            sourceType: ContentSourceType(rawValue: sourceTypeRawValue) ?? .genericFallback,
            publishedAt: publishedAt,
            fetchedAt: fetchedAt,
            expiresAt: expiresAt
        )
    }
}
