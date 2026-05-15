import Foundation

public struct AnonymizedContactContext: Equatable, Codable, Sendable {
    public var surname: String
    public var category: String
    public var tags: [String]
    public var languageCode: String
}

public struct Contact: Identifiable, Equatable, Codable, Sendable {
    public var id: UUID
    public var fullName: String
    public var surname: String
    public var category: String
    public var tags: [String]
    public var weight: Int {
        didSet {
            weight = Self.clampedWeight(weight)
        }
    }
    public var languageCode: String
    public var notes: String
    public var isEnabled: Bool
    public var createdAt: Date
    public var updatedAt: Date

    public var anonymizedContext: AnonymizedContactContext {
        AnonymizedContactContext(
            surname: surname,
            category: category,
            tags: tags,
            languageCode: languageCode
        )
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case fullName
        case surname
        case category
        case tags
        case weight
        case languageCode
        case notes
        case isEnabled
        case createdAt
        case updatedAt
    }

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
        self.weight = Self.clampedWeight(weight)
        self.languageCode = languageCode
        self.notes = notes
        self.isEnabled = isEnabled
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        self.id = try container.decode(UUID.self, forKey: .id)
        self.fullName = try container.decode(String.self, forKey: .fullName)
        self.surname = try container.decode(String.self, forKey: .surname)
        self.category = try container.decode(String.self, forKey: .category)
        self.tags = try container.decode([String].self, forKey: .tags)
        self.weight = Self.clampedWeight(try container.decode(Int.self, forKey: .weight))
        self.languageCode = try container.decode(String.self, forKey: .languageCode)
        self.notes = try container.decode(String.self, forKey: .notes)
        self.isEnabled = try container.decode(Bool.self, forKey: .isEnabled)
        self.createdAt = try container.decode(Date.self, forKey: .createdAt)
        self.updatedAt = try container.decode(Date.self, forKey: .updatedAt)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        try container.encode(id, forKey: .id)
        try container.encode(fullName, forKey: .fullName)
        try container.encode(surname, forKey: .surname)
        try container.encode(category, forKey: .category)
        try container.encode(tags, forKey: .tags)
        try container.encode(weight, forKey: .weight)
        try container.encode(languageCode, forKey: .languageCode)
        try container.encode(notes, forKey: .notes)
        try container.encode(isEnabled, forKey: .isEnabled)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(updatedAt, forKey: .updatedAt)
    }

    private static func clampedWeight(_ weight: Int) -> Int {
        min(max(weight, 1), 10)
    }
}
