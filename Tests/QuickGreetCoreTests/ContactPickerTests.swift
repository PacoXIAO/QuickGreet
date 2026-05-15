import XCTest
@testable import QuickGreetCore

final class ContactPickerTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_777_800_000)

    func testPickerExcludesDisabledContacts() {
        let enabled = makeContact(name: "张三", weight: 5, enabled: true)
        let disabled = makeContact(name: "李四", weight: 10, enabled: false)
        let picker = ContactPicker(random: SeededRandomNumberGenerator(seed: 42))

        let result = picker.pickContacts(
            from: [enabled, disabled],
            logs: [],
            now: now,
            countRange: 5...5
        )

        XCTAssertEqual(result.map(\.id), [enabled.id])
    }

    func testPickerPrioritizesContactsNotCopiedThisMonth() {
        let copiedThisMonth = makeContact(name: "张三", weight: 10, enabled: true)
        let notCopied = makeContact(name: "李四", weight: 1, enabled: true)
        let logs = [
            InteractionLog(
                contactID: copiedThisMonth.id,
                action: .copyGreeting,
                timestamp: now,
                includedLink: false,
                contentSourceType: .news
            )
        ]
        let picker = ContactPicker(random: SeededRandomNumberGenerator(seed: 1))

        let result = picker.pickContacts(
            from: [copiedThisMonth, notCopied],
            logs: logs,
            now: now,
            countRange: 1...1
        )

        XCTAssertEqual(result.map(\.id), [notCopied.id])
    }

    func testRecentCopiedContactIsDownweightedWhenAlternativesExist() {
        let recent = makeContact(name: "张三", weight: 10, enabled: true)
        let alternative = makeContact(name: "李四", weight: 5, enabled: true)
        let logs = [
            InteractionLog(
                contactID: recent.id,
                action: .copyGreetingWithLink,
                timestamp: now.addingTimeInterval(-60 * 60),
                includedLink: true,
                contentSourceType: .news
            )
        ]
        let picker = ContactPicker(random: SeededRandomNumberGenerator(seed: 5))

        let result = picker.pickContacts(
            from: [recent, alternative],
            logs: logs,
            now: now,
            countRange: 1...1
        )

        XCTAssertEqual(result.map(\.id), [alternative.id])
    }

    func testContactClampsWeightIntoSupportedRange() {
        let low = Contact(fullName: "张三", surname: "张", category: "朋友", tags: [], weight: -3)
        let high = Contact(fullName: "李四", surname: "李", category: "同事", tags: [], weight: 99)

        XCTAssertEqual(low.weight, 1)
        XCTAssertEqual(high.weight, 10)
    }

    func testContactClampsWeightAfterAssignment() {
        var contact = Contact(fullName: "王五", surname: "王", category: "朋友", tags: [], weight: 5)

        contact.weight = 0
        XCTAssertEqual(contact.weight, 1)

        contact.weight = 42
        XCTAssertEqual(contact.weight, 10)
    }

    func testContactClampsDecodedWeightIntoSupportedRange() throws {
        let data = """
        {
          "id": "00000000-0000-0000-0000-000000000001",
          "fullName": "赵六",
          "surname": "赵",
          "category": "同事",
          "tags": [],
          "weight": 99,
          "languageCode": "zh-Hans",
          "notes": "",
          "isEnabled": true,
          "createdAt": 0,
          "updatedAt": 0
        }
        """.data(using: .utf8)!

        let contact = try JSONDecoder().decode(Contact.self, from: data)

        XCTAssertEqual(contact.weight, 10)
    }

    private func makeContact(name: String, weight: Int, enabled: Bool) -> Contact {
        Contact(
            id: UUID(),
            fullName: name,
            surname: String(name.prefix(1)),
            category: "朋友",
            tags: ["AI"],
            weight: weight,
            isEnabled: enabled,
            createdAt: now,
            updatedAt: now
        )
    }
}
