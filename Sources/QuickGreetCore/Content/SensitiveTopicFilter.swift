import Foundation

public struct SensitiveTopicFilter: Sendable {
    private let blockedTerms: [String]

    public init(blockedTerms: [String] = [
        "灾难", "伤亡", "死亡", "战争", "冲突", "袭击", "政治",
        "选举", "暴力", "恐怖", "必涨", "投资建议", "稳赚",
        "可怕", "绝症", "癌症晚期"
    ]) {
        self.blockedTerms = blockedTerms
    }

    public func isAllowed(title: String, summary: String) -> Bool {
        let text = "\(title) \(summary)".lowercased()
        return !blockedTerms.contains { text.contains($0.lowercased()) }
    }

    public func filter(_ items: [ContentItem]) -> [ContentItem] {
        items.filter { isAllowed(title: $0.title, summary: $0.summary) }
    }
}
