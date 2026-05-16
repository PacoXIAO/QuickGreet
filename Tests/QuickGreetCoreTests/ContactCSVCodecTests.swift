import XCTest
@testable import QuickGreetCore

final class ContactCSVCodecTests: XCTestCase {
    func testDecodeContactsFromCSV() throws {
        let csv = """
        name,category,tags,weight,language,notes,enabled
        张三,朋友,"AI;跑步;上海",5,zh-Hans,"大学同学",true
        """
        let codec = ContactCSVCodec()

        let contacts = try codec.decode(csv)

        XCTAssertEqual(contacts.count, 1)
        XCTAssertEqual(contacts[0].fullName, "张三")
        XCTAssertEqual(contacts[0].surname, "张")
        XCTAssertEqual(contacts[0].tags, ["AI", "跑步", "上海"])
        XCTAssertEqual(contacts[0].weight, 5)
        XCTAssertTrue(contacts[0].isEnabled)
    }

    func testEncodeContactsToCSV() throws {
        let contact = Contact(fullName: "李四", surname: "李", category: "客户", tags: ["科技"], weight: 8, notes: "备注")
        let codec = ContactCSVCodec()

        let csv = try codec.encode([contact])

        XCTAssertTrue(csv.contains("name,category,tags,weight,language,notes,enabled"))
        XCTAssertTrue(csv.contains("李四,客户,科技,8,zh-Hans,备注,true"))
    }

    func testRoundTripsNotesWithCommaNewlineAndQuotes() throws {
        let contact = Contact(
            fullName: "王五",
            surname: "王",
            category: "朋友",
            tags: ["AI", "上海"],
            weight: 7,
            notes: "大学同学, said \"hi\"\nsecond line"
        )
        let codec = ContactCSVCodec()

        let csv = try codec.encode([contact])
        let decoded = try codec.decode(csv)

        XCTAssertEqual(decoded.count, 1)
        XCTAssertEqual(decoded[0].notes, contact.notes)
    }

    func testDecodeInvalidWeightThrowsExplicitError() {
        let csv = """
        name,category,tags,weight,language,notes,enabled
        张三,朋友,AI,abc,zh-Hans,备注,true
        """
        let codec = ContactCSVCodec()

        XCTAssertThrowsError(try codec.decode(csv)) { error in
            XCTAssertEqual(error as? ContactCSVError, .invalidWeight(line: 2, value: "abc"))
        }
    }

    func testDecodeZeroWeightThrowsExplicitError() {
        let csv = """
        name,category,tags,weight,language,notes,enabled
        张三,朋友,AI,0,zh-Hans,备注,true
        """
        let codec = ContactCSVCodec()

        XCTAssertThrowsError(try codec.decode(csv)) { error in
            XCTAssertEqual(error as? ContactCSVError, .invalidWeight(line: 2, value: "0"))
        }
    }

    func testDecodeWeightAboveTenThrowsExplicitError() {
        let csv = """
        name,category,tags,weight,language,notes,enabled
        张三,朋友,AI,99,zh-Hans,备注,true
        """
        let codec = ContactCSVCodec()

        XCTAssertThrowsError(try codec.decode(csv)) { error in
            XCTAssertEqual(error as? ContactCSVError, .invalidWeight(line: 2, value: "99"))
        }
    }

    func testDecodeInvalidEnabledThrowsExplicitError() {
        let csv = """
        name,category,tags,weight,language,notes,enabled
        张三,朋友,AI,5,zh-Hans,备注,maybe
        """
        let codec = ContactCSVCodec()

        XCTAssertThrowsError(try codec.decode(csv)) { error in
            XCTAssertEqual(error as? ContactCSVError, .invalidEnabled(line: 2, value: "maybe"))
        }
    }
}
