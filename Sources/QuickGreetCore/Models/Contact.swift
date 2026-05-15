import Foundation

public struct Contact: Identifiable, Equatable, Codable, Sendable {
    public var id: UUID
    public var fullName: String
    public var surname: String
    public var category: String
    public var tags: [String]
    public var weight: Int
    public var languageCode: String
    public var notes: String
    public var isEnabled: Bool
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        fullName: String,
        surname: String,
        category: String,
        tags: [String],
        weight: Int,
        languageCode: String = "zh-Hans",
        notes: String = "",
        isEnabled: Bool = true,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.fullName = fullName
        self.surname = surname
        self.category = category
        self.tags = tags
        self.weight = min(max(weight, 1), 10)
        self.languageCode = languageCode
        self.notes = notes
        self.isEnabled = isEnabled
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
