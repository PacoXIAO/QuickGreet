import Foundation

public struct CategoryProfile: Identifiable, Equatable, Codable, Sendable {
    public var id: UUID
    public var name: String
    public var toneBoundary: String

    public init(id: UUID = UUID(), name: String, toneBoundary: String) {
        self.id = id
        self.name = name
        self.toneBoundary = toneBoundary
    }

    public static let defaults: [CategoryProfile] = [
        CategoryProfile(name: "朋友", toneBoundary: "自然、轻松、像微信聊天"),
        CategoryProfile(name: "客户", toneBoundary: "克制、有用、避免过度私人"),
        CategoryProfile(name: "家人", toneBoundary: "生活化、温和、不要制造焦虑"),
        CategoryProfile(name: "同事", toneBoundary: "简洁、工作相关、不过分热络")
    ]
}
