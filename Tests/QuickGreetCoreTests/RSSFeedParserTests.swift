import XCTest
@testable import QuickGreetCore

final class RSSFeedParserTests: XCTestCase {
    func testParserExtractsRSSItems() throws {
        let xml = """
        <rss><channel>
          <title>Example Feed</title>
          <item>
            <title>AI 医疗工具更新</title>
            <description>帮助医生减少重复录入</description>
            <link>https://example.com/story</link>
            <pubDate>Fri, 15 May 2026 08:00:00 GMT</pubDate>
          </item>
        </channel></rss>
        """
        let parser = RSSFeedParser()

        let items = try parser.parse(
            Data(xml.utf8),
            sourceName: "Example Feed",
            topic: .medicalHealth,
            fetchedAt: Date(timeIntervalSince1970: 1_777_800_000)
        )

        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items[0].title, "AI 医疗工具更新")
        XCTAssertEqual(items[0].sourceURL, URL(string: "https://example.com/story"))
        XCTAssertEqual(items[0].sourceType, .news)
    }

    func testPipelineFiltersAndRanksItems() {
        let now = Date(timeIntervalSince1970: 1_777_800_000)
        let allowed = ContentItem(title: "AI 医疗工具更新", summary: "有用", sourceName: "A", sourceURL: nil, topic: .medicalHealth, sourceType: .news, publishedAt: now, fetchedAt: now, expiresAt: now.addingTimeInterval(86400))
        let blocked = ContentItem(title: "战争冲突升级", summary: "沉重", sourceName: "B", sourceURL: nil, topic: .generalFallback, sourceType: .news, publishedAt: now, fetchedAt: now, expiresAt: now.addingTimeInterval(86400))
        let pipeline = ContentPipeline(filter: SensitiveTopicFilter(), ranker: ContentRanker())

        let result = pipeline.prepare([blocked, allowed], tags: ["AI"], now: now)

        XCTAssertEqual(result.map(\.title), ["AI 医疗工具更新"])
    }
}
