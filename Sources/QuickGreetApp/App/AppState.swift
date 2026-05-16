import AppKit
import Foundation
import Observation
import QuickGreetCore

@MainActor
@Observable
final class AppState {
    struct Card: Identifiable {
        var id: UUID { contact.id }
        var contact: Contact
        var greeting: Greeting
        var copiedAt: Date?

        var copied: Bool {
            copiedAt != nil
        }
    }

    @ObservationIgnored private let store: any DataStore
    @ObservationIgnored private var picker: ContactPicker
    @ObservationIgnored private let templateEngine: any LocalGreetingGenerating
    @ObservationIgnored private let licenseGate: LicenseGate
    @ObservationIgnored private let apiKeyStore: any APIKeyStoring

    var cards: [Card] = []
    var contacts: [Contact] = []
    var newsSources: [NewsSource] = []
    var license: LicenseState = .free
    var errorMessage: String?
    var apiKey: String = ""

    init(
        store: any DataStore,
        picker: ContactPicker,
        templateEngine: any LocalGreetingGenerating,
        licenseGate: LicenseGate,
        apiKeyStore: any APIKeyStoring
    ) {
        self.store = store
        self.picker = picker
        self.templateEngine = templateEngine
        self.licenseGate = licenseGate
        self.apiKeyStore = apiKeyStore
        reload()
        refreshCards()
    }

    var badgeCount: Int {
        cards.count
    }

    func reload() {
        do {
            contacts = try store.fetchContacts()
            newsSources = try store.fetchNewsSources()
            apiKey = try apiKeyStore.readAPIKey() ?? ""
            errorMessage = nil
        } catch {
            errorMessage = "读取本地数据失败"
        }
    }

    func refreshCards() {
        do {
            let logs = try store.fetchInteractionLogs()
            let content = try store.fetchContentCache().first
            let picked = picker.pickContacts(from: contacts, logs: logs, now: Date())
            cards = picked.map { contact in
                Card(contact: contact, greeting: templateEngine.generate(contact: contact, content: content))
            }
            for card in cards {
                try store.saveInteraction(
                    InteractionLog(
                        contactID: card.contact.id,
                        action: .shown,
                        includedLink: false,
                        contentSourceType: card.greeting.sourceType
                    )
                )
            }
            errorMessage = nil
        } catch {
            errorMessage = "生成推荐失败"
        }
    }

    func regenerate(cardID: UUID) {
        guard let index = cards.firstIndex(where: { $0.id == cardID }) else { return }

        do {
            let content = try store.fetchContentCache().first
            cards[index].greeting = templateEngine.generate(contact: cards[index].contact, content: content)
            cards[index].copiedAt = nil
            try store.saveInteraction(
                InteractionLog(
                    contactID: cards[index].contact.id,
                    action: .regenerated,
                    includedLink: false,
                    contentSourceType: cards[index].greeting.sourceType
                )
            )
            errorMessage = nil
        } catch {
            errorMessage = "重新生成失败"
        }
    }

    func copy(cardID: UUID, includeLink: Bool = false) {
        guard let index = cards.firstIndex(where: { $0.id == cardID }) else { return }

        let card = cards[index]
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(includeLink ? card.greeting.textWithLink : card.greeting.text, forType: .string)

        do {
            try store.saveInteraction(
                InteractionLog(
                    contactID: card.contact.id,
                    action: includeLink ? .copyGreetingWithLink : .copyGreeting,
                    includedLink: includeLink,
                    contentSourceType: card.greeting.sourceType
                )
            )
            cards[index].copiedAt = Date()
            errorMessage = nil
        } catch {
            errorMessage = "记录复制动作失败"
        }
    }

    func saveContact(_ contact: Contact) {
        var next = contacts.filter { $0.id != contact.id }
        next.append(contact)
        guard licenseGate.canEnableContacts(next, license: license) else {
            errorMessage = "免费版最多启用 10 个联系人"
            return
        }

        do {
            var updated = contact
            updated.updatedAt = Date()
            try store.saveContact(updated)
            reload()
            refreshCards()
        } catch {
            errorMessage = "保存联系人失败"
        }
    }

    func deleteContact(_ contact: Contact) {
        do {
            try store.deleteContact(id: contact.id)
            reload()
            refreshCards()
        } catch {
            errorMessage = "删除联系人失败"
        }
    }

    func saveNewsSource(_ source: NewsSource) {
        do {
            var updated = source
            updated.updatedAt = Date()
            try store.saveNewsSource(updated)
            reload()
        } catch {
            errorMessage = "保存新闻源失败"
        }
    }

    func deleteNewsSource(_ source: NewsSource) {
        var disabled = source
        disabled.isEnabled = false
        saveNewsSource(disabled)
    }

    func saveAPIKey() {
        do {
            let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                try apiKeyStore.deleteAPIKey()
            } else {
                try apiKeyStore.saveAPIKey(trimmed)
            }
            apiKey = trimmed
            errorMessage = nil
        } catch {
            errorMessage = "保存 API Key 失败"
        }
    }
}
