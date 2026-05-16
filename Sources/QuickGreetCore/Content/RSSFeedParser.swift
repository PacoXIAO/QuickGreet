import Foundation

public enum RSSFeedParserError: Error {
    case invalidEncoding
}

public struct RSSFeedParser: Sendable {
    public init() {}

    public func parse(
        _ data: Data,
        sourceName: String,
        topic: NewsTopic,
        fetchedAt: Date
    ) throws -> [ContentItem] {
        guard let xml = String(data: data, encoding: .utf8) else {
            throw RSSFeedParserError.invalidEncoding
        }

        return blocks(named: "item", in: xml).compactMap { block in
            guard let title = value(named: "title", in: block), !title.isEmpty else { return nil }
            let description = value(named: "description", in: block) ?? ""
            let link = value(named: "link", in: block).flatMap(URL.init(string:))
            let published = value(named: "pubDate", in: block).flatMap(Self.rfc822.date(from:))
            return ContentItem(
                title: decodeEntities(title),
                summary: decodeEntities(description),
                sourceName: sourceName,
                sourceURL: link,
                topic: topic,
                sourceType: .news,
                publishedAt: published,
                fetchedAt: fetchedAt,
                expiresAt: Calendar.current.date(byAdding: .day, value: 1, to: fetchedAt) ?? fetchedAt.addingTimeInterval(86400)
            )
        }
    }

    private func blocks(named name: String, in xml: String) -> [String] {
        let pattern = "<\(name)[^>]*>(.*?)</\(name)>"
        return matches(pattern: pattern, in: xml)
    }

    private func value(named name: String, in xml: String) -> String? {
        let pattern = "<\(name)[^>]*>(.*?)</\(name)>"
        return matches(pattern: pattern, in: xml).first?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func matches(pattern: String, in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators, .caseInsensitive]) else {
            return []
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, range: range).compactMap { match in
            guard let range = Range(match.range(at: 1), in: text) else { return nil }
            return String(text[range])
        }
    }

    private func decodeEntities(_ value: String) -> String {
        value
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
    }

    private static let rfc822: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return formatter
    }()
}
