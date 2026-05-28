import Foundation
import SwiftData

public final class SwiftDataStore: DataStore, @unchecked Sendable {
    private let container: ModelContainer

    public init(container: ModelContainer) {
        self.container = container
    }

    public static func persistent() throws -> SwiftDataStore {
        let schema = Schema([StoredContact.self, StoredInteractionLog.self, StoredNewsSource.self, StoredContentItem.self])
        let container = try ModelContainer(for: schema)
        return SwiftDataStore(container: container)
    }

    public static func inMemory() throws -> SwiftDataStore {
        let schema = Schema([StoredContact.self, StoredInteractionLog.self, StoredNewsSource.self, StoredContentItem.self])
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        return SwiftDataStore(container: container)
    }

    public func fetchContacts() throws -> [Contact] {
        let descriptor = FetchDescriptor<StoredContact>(
            sortBy: [
                SortDescriptor(\.createdAt),
                SortDescriptor(\.fullName)
            ]
        )
        return try context().fetch(descriptor).map(\.contact)
    }

    public func saveContact(_ contact: Contact) throws {
        let ctx = context()
        let id = contact.id
        let descriptor = FetchDescriptor<StoredContact>(predicate: #Predicate { $0.id == id })
        if let existing = try ctx.fetch(descriptor).first {
            existing.fullName = contact.fullName
            existing.surname = contact.surname
            existing.category = contact.category
            existing.tags = contact.tags
            existing.weight = contact.weight
            existing.languageCode = contact.languageCode
            existing.notes = contact.notes
            existing.isEnabled = contact.isEnabled
            existing.createdAt = contact.createdAt
            existing.updatedAt = contact.updatedAt
        } else {
            ctx.insert(StoredContact(contact: contact))
        }
        try ctx.save()
    }

    public func deleteContact(id: UUID) throws {
        let ctx = context()
        let descriptor = FetchDescriptor<StoredContact>(predicate: #Predicate { $0.id == id })
        for item in try ctx.fetch(descriptor) {
            ctx.delete(item)
        }
        try ctx.save()
    }

    public func fetchInteractionLogs() throws -> [InteractionLog] {
        let descriptor = FetchDescriptor<StoredInteractionLog>(
            sortBy: [SortDescriptor(\.timestamp)]
        )
        return try context().fetch(descriptor).map(\.log)
    }

    public func saveInteraction(_ log: InteractionLog) throws {
        let ctx = context()
        ctx.insert(StoredInteractionLog(log: log))
        try ctx.save()
    }

    public func fetchContentCache() throws -> [ContentItem] {
        let descriptor = FetchDescriptor<StoredContentItem>(
            sortBy: [SortDescriptor(\.fetchedAt, order: .reverse)]
        )
        return try context().fetch(descriptor)
            .map(\.item)
            .sorted(by: Self.contentCacheOrder)
    }

    public func replaceContentCache(_ items: [ContentItem]) throws {
        let ctx = context()
        for item in try ctx.fetch(FetchDescriptor<StoredContentItem>()) {
            ctx.delete(item)
        }
        items.forEach { ctx.insert(StoredContentItem(item: $0)) }
        try ctx.save()
    }

    public func clearDailyCache() throws {
        let ctx = context()
        for item in try ctx.fetch(FetchDescriptor<StoredContentItem>()) {
            ctx.delete(item)
        }
        try ctx.save()
    }

    public func fetchNewsSources() throws -> [NewsSource] {
        let descriptor = FetchDescriptor<StoredNewsSource>(
            sortBy: [
                SortDescriptor(\.createdAt),
                SortDescriptor(\.name)
            ]
        )
        return try context().fetch(descriptor).compactMap(\.source)
    }

    public func saveNewsSource(_ source: NewsSource) throws {
        let ctx = context()
        let id = source.id
        let descriptor = FetchDescriptor<StoredNewsSource>(predicate: #Predicate { $0.id == id })
        let existing = try ctx.fetch(descriptor).first ?? existingNewsSource(matching: source.url, in: ctx)
        if let existing {
            existing.name = source.name
            existing.urlString = source.url.absoluteString
            existing.topicRawValue = source.topic.rawValue
            existing.isEnabled = source.isEnabled
            existing.createdAt = source.createdAt
            existing.updatedAt = source.updatedAt
        } else {
            ctx.insert(StoredNewsSource(source: source))
        }
        try ctx.save()
    }

    public func deleteNewsSource(id: UUID) throws {
        let ctx = context()
        let descriptor = FetchDescriptor<StoredNewsSource>(predicate: #Predicate { $0.id == id })
        for item in try ctx.fetch(descriptor) {
            ctx.delete(item)
        }
        try ctx.save()
    }

    private func context() -> ModelContext {
        ModelContext(container)
    }

    private func existingNewsSource(matching url: URL, in context: ModelContext) throws -> StoredNewsSource? {
        let normalizedURL = Self.normalizedURLString(url)
        return try context.fetch(FetchDescriptor<StoredNewsSource>()).first {
            guard let url = URL(string: $0.urlString) else { return false }
            return Self.normalizedURLString(url) == normalizedURL
        }
    }

    private static func normalizedURLString(_ url: URL) -> String {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url.absoluteString.lowercased()
        }

        components.scheme = components.scheme?.lowercased()
        components.host = components.host?.lowercased()
        if components.scheme == "http", components.port == 80 {
            components.port = nil
        } else if components.scheme == "https", components.port == 443 {
            components.port = nil
        }

        while components.path.count > 1 && components.path.hasSuffix("/") {
            components.path.removeLast()
        }

        return components.string ?? url.absoluteString.lowercased()
    }

    private static func contentCacheOrder(_ lhs: ContentItem, _ rhs: ContentItem) -> Bool {
        if lhs.fetchedAt != rhs.fetchedAt {
            return lhs.fetchedAt > rhs.fetchedAt
        }

        switch (lhs.publishedAt, rhs.publishedAt) {
        case let (lhsDate?, rhsDate?) where lhsDate != rhsDate:
            return lhsDate > rhsDate
        case (_?, nil):
            return true
        case (nil, _?):
            return false
        default:
            break
        }

        if lhs.title != rhs.title {
            return lhs.title < rhs.title
        }

        return lhs.id.uuidString < rhs.id.uuidString
    }
}
