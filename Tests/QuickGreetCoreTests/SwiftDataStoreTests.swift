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
}
