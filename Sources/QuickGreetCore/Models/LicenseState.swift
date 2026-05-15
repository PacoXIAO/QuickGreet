import Foundation

public enum LicenseState: Equatable, Codable, Sendable {
    case free
    case pro(provider: String, lastVerifiedAt: Date?)

    public var isPro: Bool {
        if case .pro = self { return true }
        return false
    }

    public var enabledContactLimit: Int? {
        isPro ? nil : 10
    }
}
