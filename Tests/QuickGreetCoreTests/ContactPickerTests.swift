import XCTest
@testable import QuickGreetCore

final class ContactPickerTests: XCTestCase {
    func testContactClampsWeightIntoSupportedRange() {
        let low = Contact(fullName: "张三", surname: "张", category: "朋友", tags: [], weight: -3)
        let high = Contact(fullName: "李四", surname: "李", category: "同事", tags: [], weight: 99)

        XCTAssertEqual(low.weight, 1)
        XCTAssertEqual(high.weight, 10)
    }
}
