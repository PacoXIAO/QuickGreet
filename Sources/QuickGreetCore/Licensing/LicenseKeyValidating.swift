import Foundation

public protocol LicenseKeyValidating: Sendable {
    func licenseState(for key: String, checkedAt: Date) -> LicenseState?
}

public struct FreeOnlyLicenseKeyValidator: LicenseKeyValidating {
    public init() {}

    public func licenseState(for key: String, checkedAt: Date) -> LicenseState? {
        nil
    }
}
