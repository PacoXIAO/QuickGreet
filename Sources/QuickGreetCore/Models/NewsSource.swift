import Foundation

public enum NewsTopic: String, Codable, CaseIterable, Sendable {
    case ai
    case technology
    case medicalHealth
    case generalFallback
}

public struct NewsSource: Identifiable, Equatable, Codable, Sendable {
    public var id: UUID
    public var name: String
    public var url: URL
    public var topic: NewsTopic
    public var isEnabled: Bool
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        url: URL,
        topic: NewsTopic,
        isEnabled: Bool = true,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.url = url
        self.topic = topic
        self.isEnabled = isEnabled
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
