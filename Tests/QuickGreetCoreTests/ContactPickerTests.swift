import XCTest
@testable import QuickGreetCore

final class ContactPickerTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_777_800_000)

    func testPickerExcludesDisabledContacts() {
        let enabled = makeContact(name: "张三", weight: 5, enabled: true)
        let disabled = makeContact(name: "李四", weight: 10, enabled: false)
        var picker = ContactPicker(random: SeededRandomNumberGenerator(seed: 42), calendar: gregorianCalendar)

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
        var picker = ContactPicker(random: SeededRandomNumberGenerator(seed: 1), calendar: gregorianCalendar)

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
        var picker = ContactPicker(random: SeededRandomNumberGenerator(seed: 5), calendar: gregorianCalendar)

        let result = picker.pickContacts(
            from: [recent, alternative],
            logs: logs,
            now: now,
            countRange: 1...1
        )

        XCTAssertEqual(result.map(\.id), [alternative.id])
    }

    func testRecentCopiedContactsAreStillEligibleWhenAllOptionsAreRecent() {
        let first = makeContact(name: "张三", weight: 10, enabled: true)
        let second = makeContact(name: "李四", weight: 5, enabled: true)
        let logs = [
            InteractionLog(
                contactID: first.id,
                action: .copyGreeting,
                timestamp: now.addingTimeInterval(-60 * 60),
                includedLink: false,
                contentSourceType: .news
            ),
            InteractionLog(
                contactID: second.id,
                action: .copyGreetingWithLink,
                timestamp: now.addingTimeInterval(-30 * 60),
                includedLink: true,
                contentSourceType: .news
            )
        ]
        var picker = ContactPicker(random: SeededRandomNumberGenerator(seed: 3), calendar: gregorianCalendar)

        let result = picker.pickContacts(
            from: [first, second],
            logs: logs,
            now: now,
            countRange: 1...1
        )

        XCTAssertEqual(result.count, 1)
        XCTAssertTrue([first.id, second.id].contains(result[0].id))
    }

    func testReusedPickerAdvancesRandomSequenceAcrossCalls() {
        let first = makeContact(name: "张三", weight: 1, enabled: true)
        let second = makeContact(name: "李四", weight: 1, enabled: true)
        let third = makeContact(name: "王五", weight: 1, enabled: true)
        let contacts = [first, second, third]
        var picker = ContactPicker(random: SeededRandomNumberGenerator(seed: 1), calendar: gregorianCalendar)
        var freshPicker = ContactPicker(random: SeededRandomNumberGenerator(seed: 1), calendar: gregorianCalendar)

        let firstResult = picker.pickContacts(from: contacts, logs: [], now: now, countRange: 1...1)
        let secondResult = picker.pickContacts(from: contacts, logs: [], now: now, countRange: 1...1)
        let freshResult = freshPicker.pickContacts(from: contacts, logs: [], now: now, countRange: 1...1)

        XCTAssertEqual(firstResult.map(\.id), freshResult.map(\.id))
        XCTAssertNotEqual(secondResult.map(\.id), freshResult.map(\.id))
    }

    func testPickerClampsNonPositiveCountRangeWhenContactsExist() {
        let enabled = makeContact(name: "张三", weight: 5, enabled: true)
        var picker = ContactPicker(random: SeededRandomNumberGenerator(seed: 1), calendar: gregorianCalendar)

        let result = picker.pickContacts(
            from: [enabled],
            logs: [],
            now: now,
            countRange: -1...1
        )

        XCTAssertEqual(result.map(\.id), [enabled.id])
    }

    func testPickerUsesInjectedCalendarForMonthlyCoverage() {
        let copiedOutsideInjectedMonth = makeContact(name: "张三", weight: 10, enabled: true)
        let neverCopied = makeContact(name: "李四", weight: 1, enabled: true)
        let now = date(year: 2026, month: 3, day: 1, hour: 0, minute: 30)
        let previousMonthInUTC = date(year: 2026, month: 2, day: 28, hour: 23, minute: 30)
        let logs = [
            InteractionLog(
                contactID: copiedOutsideInjectedMonth.id,
                action: .copyGreeting,
                timestamp: previousMonthInUTC,
                includedLink: false,
                contentSourceType: .news
            )
        ]
        var picker = ContactPicker(
            random: SeededRandomNumberGenerator(seed: 3),
            recentCopyCooldown: 0,
            calendar: gregorianCalendar
        )

        let result = picker.pickContacts(
            from: [copiedOutsideInjectedMonth, neverCopied],
            logs: logs,
            now: now,
            countRange: 1...1
        )

        XCTAssertEqual(result.map(\.id), [copiedOutsideInjectedMonth.id])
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

    private var gregorianCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func date(year: Int, month: Int, day: Int, hour: Int, minute: Int) -> Date {
        DateComponents(
            calendar: gregorianCalendar,
            timeZone: gregorianCalendar.timeZone,
            year: year,
            month: month,
            day: day,
            hour: hour,
            minute: minute
        ).date!
    }
}
