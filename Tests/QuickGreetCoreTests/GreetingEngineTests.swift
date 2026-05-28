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
        let engine: LocalGreetingGenerating = LocalTemplateEngine()

        let greeting = engine.generate(contact: contact, content: content)

        XCTAssertTrue(greeting.text.contains("看到"))
        XCTAssertTrue(greeting.text.contains("AI"))
        XCTAssertFalse(greeting.text.hasPrefix("张好"))
        XCTAssertFalse(greeting.text.contains("万事如意"))
        XCTAssertEqual(greeting.link, URL(string: "https://example.com/ai-health"))
    }

    func testGenericFallbackIsCopyableWithoutContent() {
        let contact = Contact(fullName: "李四", surname: "李", category: "客户", tags: [], weight: 4)
        let engine = LocalTemplateEngine()

        let greeting = engine.generate(contact: contact, content: nil)

        XCTAssertFalse(greeting.text.hasPrefix("李好"))
        XCTAssertFalse(greeting.text.isEmpty)
        XCTAssertNil(greeting.link)
    }

    func testEnglishLocalTemplateSoundsLikeSharingNews() {
        let contact = Contact(
            fullName: "Alex Smith",
            surname: "Alex",
            category: "friend",
            tags: ["AI"],
            weight: 5,
            languageCode: "en-US"
        )
        let content = ContentItem(
            title: "AI tools help doctors organize patient notes",
            summary: "They reduce repetitive entry time",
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

        XCTAssertTrue(greeting.text.contains("看到"))
        XCTAssertTrue(greeting.text.contains("AI"))
        XCTAssertFalse(greeting.text.hasPrefix("Hi Alex"))
        XCTAssertFalse(greeting.text.localizedCaseInsensitiveContains("saw"))
        XCTAssertFalse(greeting.text.contains("万事如意"))
        XCTAssertEqual(greeting.link, URL(string: "https://example.com/ai-health"))
    }

    func testEnglishFallbackIsCopyableWithoutContent() {
        let contact = Contact(
            fullName: "Jamie Lee",
            surname: "Jamie",
            category: "customer",
            tags: [],
            weight: 4,
            languageCode: "en"
        )
        let engine = LocalTemplateEngine()

        let greeting = engine.generate(contact: contact, content: nil)

        XCTAssertTrue(greeting.text.contains("刚刚想到"))
        XCTAssertFalse(greeting.text.hasPrefix("Hi Jamie"))
        XCTAssertFalse(greeting.text.contains("Thought of you"))
        XCTAssertFalse(greeting.text.isEmpty)
        XCTAssertNil(greeting.link)
    }
}
