import XCTest
@testable import QuickGreetCore

final class LicenseGateTests: XCTestCase {
    func testFreeLicenseBlocksMoreThanTenEnabledContacts() {
        let contacts = (0..<11).map { index in
            Contact(fullName: "联系人\(index)", surname: "联", category: "朋友", tags: [], weight: 5)
        }
        let gate = LicenseGate()

        XCTAssertFalse(gate.canEnableContacts(contacts, license: .free))
        XCTAssertTrue(gate.canEnableContacts(Array(contacts.prefix(10)), license: .free))
        XCTAssertTrue(gate.canEnableContacts(contacts, license: .pro(provider: "local", lastVerifiedAt: nil)))
    }

    func testOpenSourceLicenseValidatorDoesNotUnlockPro() {
        let validator = FreeOnlyLicenseKeyValidator()

        XCTAssertNil(validator.licenseState(for: "QGPRO1.example", checkedAt: Date()))
    }
}
