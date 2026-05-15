import Foundation

public enum InteractionAction: String, Codable, CaseIterable, Sendable {
    case shown
    case copyGreeting
    case copyGreetingWithLink
    case regenerated

    public var countsAsOutreach: Bool {
        self == .copyGreeting || self == .copyGreetingWithLink
    }
}

public struct InteractionLog: Identifiable, Equatable, Codable, Sendable {
    public var id: UUID
    public var contactID: UUID
    public var action: InteractionAction
    public var timestamp: Date
    public var includedLink: Bool
    public var contentSourceType: ContentSourceType

    public init(
        id: UUID = UUID(),
        contactID: UUID,
        action: InteractionAction,
        timestamp: Date = Date(),
        includedLink: Bool,
        contentSourceType: ContentSourceType
    ) {
        self.id = id
        self.contactID = contactID
        self.action = action
        self.timestamp = timestamp
        self.includedLink = includedLink
        self.contentSourceType = contentSourceType
    }
}
