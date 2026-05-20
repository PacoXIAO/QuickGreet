import Foundation

public enum BuiltInNewsSources {
    public static let defaults: [NewsSource] = [
        NewsSource(
            name: "MIT Technology Review",
            url: URL(string: "https://www.technologyreview.com/feed/")!,
            topic: .technology
        ),
        NewsSource(
            name: "ScienceDaily Top Health",
            url: URL(string: "https://www.sciencedaily.com/rss/top/health.xml")!,
            topic: .medicalHealth
        ),
        NewsSource(
            name: "Google AI Blog",
            url: URL(string: "https://blog.google/technology/ai/rss/")!,
            topic: .ai
        )
    ]
}
