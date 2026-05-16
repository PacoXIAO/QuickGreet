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
        try context().fetch(FetchDescriptor<StoredContact>()).map(\.contact)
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
        try context().fetch(FetchDescriptor<StoredInteractionLog>()).map(\.log)
    }

    public func saveInteraction(_ log: InteractionLog) throws {
        let ctx = context()
        ctx.insert(StoredInteractionLog(log: log))
        try ctx.save()
    }

    public func fetchContentCache() throws -> [ContentItem] {
        try context().fetch(FetchDescriptor<StoredContentItem>()).map(\.item)
    }

    public func replaceContentCache(_ items: [ContentItem]) throws {
        try clearDailyCache()
        let ctx = context()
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
        try context().fetch(FetchDescriptor<StoredNewsSource>()).compactMap(\.source)
    }

    public func saveNewsSource(_ source: NewsSource) throws {
        let ctx = context()
        ctx.insert(StoredNewsSource(source: source))
        try ctx.save()
    }

    private func context() -> ModelContext {
        ModelContext(container)
    }
}
