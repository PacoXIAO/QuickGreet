import Foundation

public struct Greeting: Equatable, Sendable {
    public var text: String
    public var link: URL?
    public var sourceType: ContentSourceType

    public init(text: String, link: URL?, sourceType: ContentSourceType) {
        self.text = text
        self.link = link
        self.sourceType = sourceType
    }

    public var textWithLink: String {
        guard let link else { return text }
        return "\(text)\n\(link.absoluteString)"
    }
}

public protocol LocalGreetingGenerating: Sendable {
    func generate(contact: Contact, content: ContentItem?) -> Greeting
}
