import Foundation

public struct LocalTemplateEngine: GreetingGenerating {
    public init() {}

    public func generate(contact: Contact, content: ContentItem?) -> Greeting {
        guard let content else {
            return Greeting(
                text: "\(contact.surname)好，刚刚想到你，最近有空可以聊聊近况。",
                link: nil,
                sourceType: .genericFallback
            )
        }

        let topic = contact.tags.first ?? readableTopic(content.topic)
        let text = "\(contact.surname)好，看到一条\(topic)相关的消息：\(content.title)。感觉可能和你关注的方向有点关系，顺手发你看看。"
        return Greeting(text: text, link: content.sourceURL, sourceType: content.sourceType)
    }

    private func readableTopic(_ topic: NewsTopic) -> String {
        switch topic {
        case .ai:
            return "AI"
        case .technology:
            return "科技"
        case .medicalHealth:
            return "医疗健康"
        case .generalFallback:
            return "今天"
        }
    }
}
