import Foundation

public enum RSSFeedParserError: Error {
    case invalidEncoding
    case malformedXML
}

public struct RSSFeedParser: Sendable {
    public init() {}

    public func parse(
        _ data: Data,
        sourceName: String,
        topic: NewsTopic,
        fetchedAt: Date
    ) throws -> [ContentItem] {
        let delegate = RSSFeedXMLParserDelegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.shouldResolveExternalEntities = false

        guard parser.parse() else {
            throw RSSFeedParserError.malformedXML
        }

        return delegate.items.compactMap { item in
            let title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else { return nil }

            return ContentItem(
                title: title,
                summary: item.description.trimmingCharacters(in: .whitespacesAndNewlines),
                sourceName: sourceName,
                sourceURL: Self.validHTTPURL(from: item.link),
                topic: topic,
                sourceType: .news,
                publishedAt: Self.parseRSSDate(item.pubDate),
                fetchedAt: fetchedAt,
                expiresAt: fetchedAt.addingTimeInterval(86400)
            )
        }
    }

    private static func validHTTPURL(from value: String) -> URL? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme),
              url.host != nil else {
            return nil
        }

        return url
    }

    private static func parseRSSDate(_ value: String) -> Date? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return nil
        }

        let formats = [
            "EEE, dd MMM yyyy HH:mm:ss zzz",
            "dd MMM yyyy HH:mm:ss zzz",
            "EEE, dd MMM yyyy HH:mm zzz",
            "EEE, dd MMM yyyy HH:mm:ss Z"
        ]

        for format in formats {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            formatter.dateFormat = format

            if let date = formatter.date(from: trimmed) {
                return date
            }
        }

        return nil
    }
}

private struct ParsedRSSItem {
    var title = ""
    var description = ""
    var link = ""
    var pubDate = ""
}

private final class RSSFeedXMLParserDelegate: NSObject, XMLParserDelegate {
    private(set) var items: [ParsedRSSItem] = []

    private var currentItem: ParsedRSSItem?
    private var currentElement: String?

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        let name = elementName.lowercased()

        if name == "item" {
            currentItem = ParsedRSSItem()
            currentElement = nil
            return
        }

        guard currentItem != nil, ["title", "description", "link", "pubdate"].contains(name) else {
            return
        }

        currentElement = name
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        append(string)
    }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        guard let value = String(data: CDATABlock, encoding: .utf8) else {
            return
        }

        append(value)
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        let name = elementName.lowercased()

        if name == "item" {
            if let item = currentItem {
                items.append(item)
            }
            currentItem = nil
            currentElement = nil
            return
        }

        if name == currentElement {
            currentElement = nil
        }
    }

    private func append(_ value: String) {
        guard let currentElement else {
            return
        }

        switch currentElement {
        case "title":
            currentItem?.title += value
        case "description":
            currentItem?.description += value
        case "link":
            currentItem?.link += value
        case "pubdate":
            currentItem?.pubDate += value
        default:
            break
        }
    }
}
