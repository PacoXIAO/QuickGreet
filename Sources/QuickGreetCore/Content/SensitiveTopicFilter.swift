import Foundation

public struct SensitiveTopicFilter: Sendable {
    private let blockedTerms: [String]

    public init(blockedTerms: [String] = [
        "灾难", "伤亡", "死亡", "战争", "冲突", "袭击", "政治",
        "选举", "暴力", "恐怖", "必涨", "投资建议", "稳赚",
        "可怕", "绝症", "癌症晚期", "war", "conflict", "election",
        "politics", "political", "violence", "violent", "attack",
        "terror", "terrorism", "death", "dead", "disaster", "casualty",
        "casualties", "investment advice", "stock pick", "stock picks",
        "guaranteed profit", "sure gain", "frightening", "scary",
        "terminal cancer", "cancer death", "cancer risk"
    ]) {
        self.blockedTerms = blockedTerms
    }

    public func isAllowed(title: String, summary: String) -> Bool {
        let text = "\(title) \(summary)".lowercased()
        return !blockedTerms.contains { matches(blockedTerm: $0, in: text) }
    }

    public func filter(_ items: [ContentItem]) -> [ContentItem] {
        items.filter { isAllowed(title: $0.title, summary: $0.summary) }
    }

    private func matches(blockedTerm: String, in text: String) -> Bool {
        let normalizedTerm = blockedTerm.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalizedTerm.isEmpty else {
            return false
        }

        guard isLatinTerm(normalizedTerm) else {
            return text.contains(normalizedTerm)
        }

        let pattern = "(?<![A-Za-z0-9])\(NSRegularExpression.escapedPattern(for: normalizedTerm))(?![A-Za-z0-9])"
        return text.range(of: pattern, options: .regularExpression) != nil
    }

    private func isLatinTerm(_ value: String) -> Bool {
        value.unicodeScalars.allSatisfy { scalar in
            (65...90).contains(scalar.value)
                || (97...122).contains(scalar.value)
                || (48...57).contains(scalar.value)
                || scalar.value == 32
        }
    }
}
