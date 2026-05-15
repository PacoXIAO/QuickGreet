import XCTest
@testable import QuickGreetCore

final class ModelTests: XCTestCase {
    func testContactExposesAnonymizedContextWithoutFullNameOrNotes() {
        let contact = Contact(
            fullName: "张小明",
            surname: "张",
            category: "客户",
            tags: ["AI", "医疗健康"],
            weight: 8,
            notes: "正在谈一个很私密的项目"
        )

        let context = contact.anonymizedContext

        XCTAssertEqual(context.surname, "张")
        XCTAssertEqual(context.category, "客户")
        XCTAssertEqual(context.tags, ["AI", "医疗健康"])
        XCTAssertEqual(context.languageCode, "zh-Hans")
        XCTAssertFalse(String(describing: context).contains("张小明"))
        XCTAssertFalse(String(describing: context).contains("私密"))
    }

    func testInteractionLogMarksCopyActionsAsOutreach() {
        XCTAssertTrue(InteractionAction.copyGreeting.countsAsOutreach)
        XCTAssertTrue(InteractionAction.copyGreetingWithLink.countsAsOutreach)
        XCTAssertFalse(InteractionAction.shown.countsAsOutreach)
        XCTAssertFalse(InteractionAction.regenerated.countsAsOutreach)
    }

    func testFreeLicenseLimitsEnabledContactsToTen() {
        XCTAssertEqual(LicenseState.free.enabledContactLimit, 10)
        XCTAssertNil(LicenseState.pro(provider: "local", lastVerifiedAt: nil).enabledContactLimit)
    }

    func testProLicenseStatePreservesMetadataThroughCodableRoundTrip() throws {
        let date = Date(timeIntervalSince1970: 1_777_800_000)
        let original = LicenseState.pro(provider: "paddle", lastVerifiedAt: date)

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(LicenseState.self, from: data)

        XCTAssertEqual(decoded, original)
    }
}
