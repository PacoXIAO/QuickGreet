import XCTest
@testable import QuickGreetCore

final class ContactPickerTests: XCTestCase {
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
}
