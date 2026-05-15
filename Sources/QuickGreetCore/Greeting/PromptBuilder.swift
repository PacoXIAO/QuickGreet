import Foundation

public struct PromptBuilder: Sendable {
    public init() {}

    public func buildPrompt(
        contact: AnonymizedContactContext,
        contentTitle: String,
        contentSummary: String
    ) -> String {
        """
        你是 QuickGreet 的问候语生成器。请写一条微信聊天场景里的自然短消息。

        原则：
        - 像分享一条消息，不像正式祝福
        - 不油腻，不夸张，不使用万事如意这类套话
        - 输出语言：\(contact.languageCode)
        - 可称呼对方为：\(contact.surname)
        - 关系分类：\(contact.category)
        - 对方标签：\(contact.tags.joined(separator: "、"))

        可参考消息：
        标题：\(contentTitle)
        摘要：\(contentSummary)

        只输出最终可复制的聊天内容。
        """
    }
}
