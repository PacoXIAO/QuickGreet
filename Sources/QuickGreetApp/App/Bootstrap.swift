import Foundation
import QuickGreetCore

struct Bootstrap {
    @MainActor
    static func makeAppState() -> AppState {
        let store: any DataStore
        do {
            store = try SwiftDataStore.persistent()
        } catch {
            store = InMemoryFallbackStore()
        }

        return AppState(
            store: store,
            picker: ContactPicker(),
            templateEngine: LocalTemplateEngine(),
            licenseGate: LicenseGate(),
            licenseKeyValidator: makeLicenseKeyValidator(),
            apiKeyStore: KeychainAPIKeyStore(),
            modelProvider: OpenAICompatibleModelGreetingProvider()
        )
    }

    private static func makeLicenseKeyValidator() -> any LicenseKeyValidating {
        #if QUICKGREET_PRO_LICENSE
        ProLicenseKeyValidator()
        #else
        FreeOnlyLicenseKeyValidator()
        #endif
    }
}

final class InMemoryFallbackStore: DataStore, @unchecked Sendable {
    private let lock = NSLock()
    private var contacts: [Contact] = []
    private var logs: [InteractionLog] = []
    private var cache: [ContentItem] = []
    private var sources: [NewsSource] = []

    func fetchContacts() throws -> [Contact] {
        lock.withLock { contacts }
    }

    func saveContact(_ contact: Contact) throws {
        lock.withLock {
            contacts.removeAll { $0.id == contact.id }
            contacts.append(contact)
        }
    }

    func deleteContact(id: UUID) throws {
        lock.withLock {
            contacts.removeAll { $0.id == id }
        }
    }

    func fetchInteractionLogs() throws -> [InteractionLog] {
        lock.withLock { logs }
    }

    func saveInteraction(_ log: InteractionLog) throws {
        lock.withLock {
            logs.append(log)
        }
    }

    func fetchContentCache() throws -> [ContentItem] {
        lock.withLock { cache }
    }

    func replaceContentCache(_ items: [ContentItem]) throws {
        lock.withLock {
            cache = items
        }
    }

    func clearDailyCache() throws {
        lock.withLock {
            cache = []
        }
    }

    func fetchNewsSources() throws -> [NewsSource] {
        lock.withLock { sources }
    }

    func saveNewsSource(_ source: NewsSource) throws {
        lock.withLock {
            sources.removeAll { $0.id == source.id || $0.url == source.url }
            sources.append(source)
        }
    }

    func deleteNewsSource(id: UUID) throws {
        lock.withLock {
            sources.removeAll { $0.id == id }
        }
    }
}
