import XCTest
import SwiftData
@testable import QuickGreetCore

final class SwiftDataStoreTests: XCTestCase {
    func testStoreSavesAndFetchesContacts() throws {
        let store = try SwiftDataStore.inMemory()
        let contact = Contact(fullName: "张三", surname: "张", category: "朋友", tags: ["AI"], weight: 6)

        try store.saveContact(contact)
        let contacts = try store.fetchContacts()

        XCTAssertEqual(contacts.count, 1)
        XCTAssertEqual(contacts[0].fullName, "张三")
        XCTAssertEqual(contacts[0].tags, ["AI"])
    }

    func testStoreLogsCopyInteractionWithoutGreetingText() throws {
        let store = try SwiftDataStore.inMemory()
        let contact = Contact(fullName: "李四", surname: "李", category: "客户", tags: [], weight: 8)
        try store.saveContact(contact)

        try store.saveInteraction(
            InteractionLog(contactID: contact.id, action: .copyGreeting, includedLink: false, contentSourceType: .news)
        )

        let logs = try store.fetchInteractionLogs()
        XCTAssertEqual(logs.count, 1)
        XCTAssertEqual(logs[0].action, .copyGreeting)
    }

    func testUpdatingContactReplacesCreatedAt() throws {
        let store = try SwiftDataStore.inMemory()
        let contactID = UUID()
        let originalCreatedAt = Date(timeIntervalSince1970: 100)
        let replacementCreatedAt = Date(timeIntervalSince1970: 200)
        let original = Contact(
            id: contactID,
            fullName: "王五",
            surname: "王",
            category: "朋友",
            tags: [],
            weight: 5,
            createdAt: originalCreatedAt,
            updatedAt: originalCreatedAt
        )
        let replacement = Contact(
            id: contactID,
            fullName: "王五",
            surname: "王",
            category: "同事",
            tags: ["AI"],
            weight: 7,
            createdAt: replacementCreatedAt,
            updatedAt: replacementCreatedAt
        )

        try store.saveContact(original)
        try store.saveContact(replacement)

        let contacts = try store.fetchContacts()
        XCTAssertEqual(contacts.count, 1)
        XCTAssertEqual(contacts[0].createdAt, replacementCreatedAt)
        XCTAssertEqual(contacts[0].category, "同事")
    }

    func testReplaceContentCacheLeavesOnlyNewItems() throws {
        let store = try SwiftDataStore.inMemory()
        let oldItem = contentItem(title: "Old", fetchedAt: Date(timeIntervalSince1970: 100))
        let newItem = contentItem(title: "New", fetchedAt: Date(timeIntervalSince1970: 200))

        try store.replaceContentCache([oldItem])
        try store.replaceContentCache([newItem])

        let cache = try store.fetchContentCache()
        XCTAssertEqual(cache.map(\.title), ["New"])
    }

    func testSavingNewsSourceWithSameURLUpdatesExistingSource() throws {
        let store = try SwiftDataStore.inMemory()
        let originalID = UUID()
        let originalCreatedAt = Date(timeIntervalSince1970: 100)
        let replacementCreatedAt = Date(timeIntervalSince1970: 200)
        let original = NewsSource(
            id: originalID,
            name: "Original",
            url: URL(string: "https://example.com/rss")!,
            topic: .technology,
            isEnabled: true,
            createdAt: originalCreatedAt,
            updatedAt: originalCreatedAt
        )
        let replacement = NewsSource(
            id: UUID(),
            name: "Replacement",
            url: URL(string: "HTTPS://EXAMPLE.COM/rss/")!,
            topic: .ai,
            isEnabled: false,
            createdAt: replacementCreatedAt,
            updatedAt: replacementCreatedAt
        )

        try store.saveNewsSource(original)
        try store.saveNewsSource(replacement)

        let sources = try store.fetchNewsSources()
        XCTAssertEqual(sources.count, 1)
        XCTAssertEqual(sources[0].id, originalID)
        XCTAssertEqual(sources[0].name, "Replacement")
        XCTAssertEqual(sources[0].topic, .ai)
        XCTAssertFalse(sources[0].isEnabled)
    }

    func testFetchContactsUsesStableCreatedAtThenNameOrdering() throws {
        let store = try SwiftDataStore.inMemory()
        let later = Date(timeIntervalSince1970: 200)
        let earlier = Date(timeIntervalSince1970: 100)

        try store.saveContact(Contact(fullName: "赵六", surname: "赵", category: "朋友", tags: [], weight: 5, createdAt: later))
        try store.saveContact(Contact(fullName: "阿明", surname: "阿", category: "朋友", tags: [], weight: 5, createdAt: earlier))
        try store.saveContact(Contact(fullName: "阿强", surname: "阿", category: "朋友", tags: [], weight: 5, createdAt: earlier))

        XCTAssertEqual(try store.fetchContacts().map(\.fullName), ["阿明", "阿强", "赵六"])
    }

    func testFetchContentCacheReturnsNewestFetchedItemFirst() throws {
        let store = try SwiftDataStore.inMemory()
        let older = contentItem(title: "Older", fetchedAt: Date(timeIntervalSince1970: 100))
        let newer = contentItem(title: "Newer", fetchedAt: Date(timeIntervalSince1970: 200))

        try store.replaceContentCache([older, newer])

        XCTAssertEqual(try store.fetchContentCache().map(\.title), ["Newer", "Older"])
    }

    private func contentItem(title: String, fetchedAt: Date) -> ContentItem {
        ContentItem(
            title: title,
            summary: "\(title) summary",
            sourceName: "Example",
            sourceURL: URL(string: "https://example.com/\(title)")!,
            topic: .technology,
            sourceType: .news,
            publishedAt: fetchedAt,
            fetchedAt: fetchedAt,
            expiresAt: fetchedAt.addingTimeInterval(86_400)
        )
    }
}
