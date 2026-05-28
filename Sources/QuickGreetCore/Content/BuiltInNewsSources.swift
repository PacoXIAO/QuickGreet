import Foundation

public enum BuiltInNewsSources {
    public static let defaults: [NewsSource] = [
        NewsSource(
            name: "36氪",
            url: URL(string: "https://36kr.com/feed")!,
            topic: .technology
        ),
        NewsSource(
            name: "36氪快讯",
            url: URL(string: "https://36kr.com/feed-newsflash")!,
            topic: .technology
        ),
        NewsSource(
            name: "爱范儿",
            url: URL(string: "https://www.ifanr.com/feed")!,
            topic: .technology
        ),
        NewsSource(
            name: "少数派",
            url: URL(string: "https://sspai.com/feed")!,
            topic: .technology
        )
    ]

    public static func fallbackItems(fetchedAt: Date = Date()) -> [ContentItem] {
        [
            ContentItem(
                title: "AI 助手正在进入更多日常办公工具",
                summary: "文档整理、会议摘要和资料检索正在变得更轻量，适合拿来开启一次自然交流。",
                sourceName: "QuickGreet",
                sourceURL: URL(string: "https://36kr.com/")!,
                topic: .ai,
                sourceType: .localTemplate,
                publishedAt: fetchedAt,
                fetchedAt: fetchedAt,
                expiresAt: fetchedAt.addingTimeInterval(86400)
            ),
            ContentItem(
                title: "健康管理应用更重视睡眠和运动恢复",
                summary: "很多产品开始把日常数据转成简单建议，适合关心健康和生活节奏的人。",
                sourceName: "QuickGreet",
                sourceURL: URL(string: "https://www.guokr.com/")!,
                topic: .medicalHealth,
                sourceType: .localTemplate,
                publishedAt: fetchedAt,
                fetchedAt: fetchedAt,
                expiresAt: fetchedAt.addingTimeInterval(86400)
            ),
            ContentItem(
                title: "轻量自动化工具帮小团队减少重复工作",
                summary: "从客户跟进到信息整理，低门槛自动化正在成为不少团队的实用选择。",
                sourceName: "QuickGreet",
                sourceURL: URL(string: "https://www.ifanr.com/")!,
                topic: .technology,
                sourceType: .localTemplate,
                publishedAt: fetchedAt,
                fetchedAt: fetchedAt,
                expiresAt: fetchedAt.addingTimeInterval(86400)
            )
        ]
    }
}
