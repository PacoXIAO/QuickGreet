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

    func testParserExtractsCDATAWithoutWrappers() throws {
        let xml = """
        <rss><channel><item>
          <title><![CDATA[AI 医疗 & 诊断]]></title>
          <description><![CDATA[帮助医生减少 <重复录入>]]></description>
        </item></channel></rss>
        """
        let parser = RSSFeedParser()

        let items = try parser.parse(
            Data(xml.utf8),
            sourceName: "Example Feed",
            topic: .medicalHealth,
            fetchedAt: Date(timeIntervalSince1970: 1_777_800_000)
        )

        XCTAssertEqual(items.first?.title, "AI 医疗 & 诊断")
        XCTAssertEqual(items.first?.summary, "帮助医生减少 <重复录入>")
    }

    func testParserDecodesEntityEscapedLinkQueryString() throws {
        let xml = """
        <rss><channel><item>
          <title>AI 医疗工具更新</title>
          <link>https://example.com/story?a=1&amp;b=2</link>
        </item></channel></rss>
        """
        let parser = RSSFeedParser()

        let items = try parser.parse(
            Data(xml.utf8),
            sourceName: "Example Feed",
            topic: .medicalHealth,
            fetchedAt: Date(timeIntervalSince1970: 1_777_800_000)
        )

        XCTAssertEqual(items.first?.sourceURL, URL(string: "https://example.com/story?a=1&b=2"))
    }

    func testParserParsesCommonRSSDateVariants() throws {
        let dateStrings = [
            "Fri, 15 May 2026 08:00:00 GMT",
            "15 May 2026 08:00:00 GMT",
            "Fri, 15 May 2026 08:00 GMT",
            "Fri, 15 May 2026 08:00:00 +0000"
        ]
        let parser = RSSFeedParser()

        for dateString in dateStrings {
            let xml = """
            <rss><channel><item>
              <title>AI 医疗工具更新</title>
              <pubDate>\(dateString)</pubDate>
            </item></channel></rss>
            """

            let items = try parser.parse(
                Data(xml.utf8),
                sourceName: "Example Feed",
                topic: .medicalHealth,
                fetchedAt: Date(timeIntervalSince1970: 1_777_800_000)
            )

            XCTAssertNotNil(items.first?.publishedAt, dateString)
        }
    }

    func testParserThrowsOnMalformedXML() {
        let xml = """
        <rss><channel><item>
          <title>AI 医疗工具更新</title>
        </channel></rss>
        """
        let parser = RSSFeedParser()

        XCTAssertThrowsError(try parser.parse(
            Data(xml.utf8),
            sourceName: "Example Feed",
            topic: .medicalHealth,
            fetchedAt: Date(timeIntervalSince1970: 1_777_800_000)
        ))
    }

    func testParserIgnoresRelativeAndNonHTTPLinks() throws {
        let xml = """
        <rss><channel>
          <item>
            <title>Relative link</title>
            <link>/story</link>
          </item>
          <item>
            <title>Script link</title>
            <link>javascript:alert(1)</link>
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

        XCTAssertEqual(items.count, 2)
        XCTAssertNil(items[0].sourceURL)
        XCTAssertNil(items[1].sourceURL)
    }

    func testPipelineFiltersAndRanksItems() {
        let now = Date(timeIntervalSince1970: 1_777_800_000)
        let allowed = ContentItem(title: "AI 医疗工具更新", summary: "有用", sourceName: "A", sourceURL: nil, topic: .medicalHealth, sourceType: .news, publishedAt: now, fetchedAt: now, expiresAt: now.addingTimeInterval(86400))
        let blocked = ContentItem(title: "战争冲突升级", summary: "沉重", sourceName: "B", sourceURL: nil, topic: .generalFallback, sourceType: .news, publishedAt: now, fetchedAt: now, expiresAt: now.addingTimeInterval(86400))
        let pipeline = ContentPipeline(filter: SensitiveTopicFilter(), ranker: ContentRanker())

        let result = pipeline.prepare([blocked, allowed], tags: ["AI"], now: now)

        XCTAssertEqual(result.map(\.title), ["AI 医疗工具更新"])
    }

    func testPipelineFiltersExpiredItems() {
        let now = Date(timeIntervalSince1970: 1_777_800_000)
        let live = ContentItem(title: "AI 医疗工具更新", summary: "有用", sourceName: "A", sourceURL: nil, topic: .medicalHealth, sourceType: .news, publishedAt: now, fetchedAt: now, expiresAt: now.addingTimeInterval(86400))
        let expired = ContentItem(title: "过期内容", summary: "有用", sourceName: "B", sourceURL: nil, topic: .medicalHealth, sourceType: .news, publishedAt: now, fetchedAt: now, expiresAt: now.addingTimeInterval(-1))
        let pipeline = ContentPipeline(filter: SensitiveTopicFilter(), ranker: ContentRanker())

        let result = pipeline.prepare([expired, live], tags: ["AI"], now: now)

        XCTAssertEqual(result.map(\.title), ["AI 医疗工具更新"])
    }
}
