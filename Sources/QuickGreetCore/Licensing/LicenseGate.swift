import Foundation

public struct LicenseGate: Sendable {
    public init() {}

    public func canEnableContacts(_ contacts: [Contact], license: LicenseState) -> Bool {
        guard let limit = license.enabledContactLimit else { return true }
        return contacts.filter(\.isEnabled).count <= limit
    }

    public func canUseCSVImportExport(license: LicenseState) -> Bool {
        license.isPro
    }
}
