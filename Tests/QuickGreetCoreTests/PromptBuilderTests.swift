import XCTest
@testable import QuickGreetCore

final class PromptBuilderTests: XCTestCase {
    func testPromptDoesNotContainFullNameOrNotes() {
        let contact = Contact(
            fullName: "王小红",
            surname: "王",
            category: "客户",
            tags: ["医疗健康"],
            weight: 7,
            notes: "只存在本地的隐私备注"
        )
        let builder = PromptBuilder()

        let prompt = builder.buildPrompt(
            contact: contact.anonymizedContext,
            contentTitle: "AI 医疗新闻",
            contentSummary: "一个轻量新闻摘要"
        )

        XCTAssertTrue(prompt.contains("王"))
        XCTAssertTrue(prompt.contains("客户"))
        XCTAssertTrue(prompt.contains("医疗健康"))
        XCTAssertFalse(prompt.contains("王小红"))
        XCTAssertFalse(prompt.contains("隐私备注"))
    }
}
