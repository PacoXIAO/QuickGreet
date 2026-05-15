import XCTest
@testable import QuickGreetCore

final class SensitiveTopicFilterTests: XCTestCase {
    func testFilterRejectsHeavyOrRiskyTopics() {
        let filter = SensitiveTopicFilter()

        XCTAssertFalse(filter.isAllowed(title: "重大灾难造成多人伤亡", summary: "救援仍在继续"))
        XCTAssertFalse(filter.isAllowed(title: "某国战争冲突升级", summary: "局势紧张"))
        XCTAssertFalse(filter.isAllowed(title: "明日必涨股票推荐", summary: "投资建议"))
        XCTAssertFalse(filter.isAllowed(title: "这种疾病非常可怕", summary: "恐吓式健康内容"))
    }

    func testFilterRejectsEnglishHeavyOrRiskyTopics() {
        let filter = SensitiveTopicFilter()

        XCTAssertFalse(filter.isAllowed(title: "War conflict escalates", summary: "Regional tensions rise"))
        XCTAssertFalse(filter.isAllowed(title: "Election violence", summary: "Attack reported near polling site"))
        XCTAssertFalse(filter.isAllowed(title: "Investment advice", summary: "Stock picks for fast gains"))
        XCTAssertFalse(filter.isAllowed(title: "Cancer death risk", summary: "Frightening medical warning"))
    }

    func testFilterAllowsUsefulTechnologyAndHealthTopics() {
        let filter = SensitiveTopicFilter()

        XCTAssertTrue(filter.isAllowed(title: "AI 辅助医生整理病历", summary: "减少重复录入时间"))
        XCTAssertTrue(filter.isAllowed(title: "新型可穿戴设备关注睡眠质量", summary: "偏生活方式的健康科技"))
    }

    func testFilterAllowsBenignEnglishWordsContainingBlockedTerms() {
        let filter = SensitiveTopicFilter()

        XCTAssertTrue(filter.isAllowed(
            title: "Software update improves health records",
            summary: "A useful release for clinics"
        ))
        XCTAssertTrue(filter.isAllowed(
            title: "Hardware release focuses on battery life",
            summary: "Consumer technology news"
        ))
        XCTAssertTrue(filter.isAllowed(
            title: "Selection tool helps researchers organize papers",
            summary: "A productivity feature"
        ))
        XCTAssertTrue(filter.isAllowed(
            title: "Deadline reminder app adds calendar sync",
            summary: "A lightweight productivity update"
        ))
    }

    func testRankerPrefersMatchingTagsAndRecentNews() {
        let now = Date(timeIntervalSince1970: 1_777_800_000)
        let items = [
            item(title: "普通科技资讯", topic: .technology, fetchedAt: now.addingTimeInterval(-1000)),
            item(title: "AI 医疗工具更新", topic: .medicalHealth, fetchedAt: now)
        ]
        let ranker = ContentRanker()

        let ranked = ranker.rank(items, forTags: ["AI", "医疗健康"], now: now)

        XCTAssertEqual(ranked.first?.title, "AI 医疗工具更新")
    }

    func testRankerDoesNotMatchShortLatinTagsInsideWords() {
        let now = Date(timeIntervalSince1970: 1_777_800_000)
        let items = [
            item(title: "Rain forecast", topic: .generalFallback, fetchedAt: now),
            item(title: "Robotics platform update", topic: .technology, fetchedAt: now)
        ]
        let ranker = ContentRanker()

        let ranked = ranker.rank(items, forTags: ["", "  ", "AI"], now: now)

        XCTAssertEqual(ranked.first?.title, "Robotics platform update")
    }

    func testRankerCapsFuturePublishedAtFreshness() {
        let now = Date(timeIntervalSince1970: 1_777_800_000)
        let future = now.addingTimeInterval(60 * 60 * 24 * 10)
        let items = [
            item(title: "Future general note", topic: .generalFallback, fetchedAt: future),
            item(title: "AI medical workflow", topic: .medicalHealth, fetchedAt: now)
        ]
        let ranker = ContentRanker()

        let ranked = ranker.rank(items, forTags: ["AI"], now: now)

        XCTAssertEqual(ranked.first?.title, "AI medical workflow")
    }

    private func item(title: String, topic: NewsTopic, fetchedAt: Date) -> ContentItem {
        ContentItem(
            title: title,
            summary: title,
            sourceName: "Test",
            sourceURL: URL(string: "https://example.com"),
            topic: topic,
            sourceType: .news,
            publishedAt: fetchedAt,
            fetchedAt: fetchedAt,
            expiresAt: fetchedAt.addingTimeInterval(60 * 60 * 24)
        )
    }
}
