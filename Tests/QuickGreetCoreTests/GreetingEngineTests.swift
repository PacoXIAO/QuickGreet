import XCTest
@testable import QuickGreetCore

final class GreetingEngineTests: XCTestCase {
    func testLocalTemplateSoundsLikeSharingNews() {
        let contact = Contact(fullName: "张三", surname: "张", category: "朋友", tags: ["AI"], weight: 5)
        let content = ContentItem(
            title: "AI 工具开始帮助医生整理病历",
            summary: "减少重复录入时间",
            sourceName: "Example",
            sourceURL: URL(string: "https://example.com/ai-health"),
            topic: .medicalHealth,
            sourceType: .news,
            publishedAt: Date(),
            fetchedAt: Date(),
            expiresAt: Date().addingTimeInterval(86400)
        )
        let engine = LocalTemplateEngine()

        let greeting = engine.generate(contact: contact, content: content)

        XCTAssertTrue(greeting.text.contains("张"))
        XCTAssertTrue(greeting.text.contains("看到"))
        XCTAssertTrue(greeting.text.contains("AI"))
        XCTAssertFalse(greeting.text.contains("万事如意"))
        XCTAssertEqual(greeting.link, URL(string: "https://example.com/ai-health"))
    }

    func testGenericFallbackIsCopyableWithoutContent() {
        let contact = Contact(fullName: "李四", surname: "李", category: "客户", tags: [], weight: 4)
        let engine = LocalTemplateEngine()

        let greeting = engine.generate(contact: contact, content: nil)

        XCTAssertTrue(greeting.text.contains("李"))
        XCTAssertFalse(greeting.text.isEmpty)
        XCTAssertNil(greeting.link)
    }
}
