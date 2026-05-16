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
    @ObservationIgnored private let modelProvider: any ModelGreetingProviding
    @ObservationIgnored private let promptBuilder: PromptBuilder
    @ObservationIgnored private let feedFetcher: any FeedFetching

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
        apiKeyStore: any APIKeyStoring,
        modelProvider: any ModelGreetingProviding = DisabledModelGreetingProvider(),
        promptBuilder: PromptBuilder = PromptBuilder(),
        feedFetcher: any FeedFetching = URLSessionFeedFetcher()
    ) {
        self.store = store
        self.picker = picker
        self.templateEngine = templateEngine
        self.licenseGate = licenseGate
        self.apiKeyStore = apiKeyStore
        self.modelProvider = modelProvider
        self.promptBuilder = promptBuilder
        self.feedFetcher = feedFetcher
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
            errorMessage = nil
        } catch {
            errorMessage = "生成推荐失败"
        }
    }

    func refreshContentCache() {
        Task {
            do {
                let storedSources = try store.fetchNewsSources()
                let sources = storedSources.isEmpty ? BuiltInNewsSources.defaults : storedSources.filter(\.isEnabled)
                let now = Date()
                var fetchedItems: [ContentItem] = []

                for source in sources {
                    do {
                        fetchedItems += try await feedFetcher.fetch(source: source, fetchedAt: now)
                    } catch {
                        continue
                    }
                }

                guard !fetchedItems.isEmpty else {
                    errorMessage = "新闻刷新失败，已使用本地模板"
                    refreshCards()
                    return
                }

                let pipeline = ContentPipeline(filter: SensitiveTopicFilter(), ranker: ContentRanker())
                let tags = contacts.flatMap(\.tags)
                let preparedItems = pipeline.prepare(fetchedItems, tags: tags, now: now)
                try store.replaceContentCache(preparedItems)
                refreshCards()
                errorMessage = nil
            } catch {
                errorMessage = "新闻刷新失败，已使用本地模板"
                refreshCards()
            }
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

    @discardableResult
    func saveContact(_ contact: Contact) -> Bool {
        var next = contacts.filter { $0.id != contact.id }
        next.append(contact)
        guard canSaveContactChange(nextContacts: next) else {
            errorMessage = "免费版最多启用 10 个联系人"
            return false
        }

        do {
            var updated = contact
            updated.updatedAt = Date()
            try store.saveContact(updated)
            reload()
            refreshCards()
            return true
        } catch {
            errorMessage = "保存联系人失败"
            return false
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

    @discardableResult
    func saveNewsSource(_ source: NewsSource) -> Bool {
        do {
            var updated = source
            updated.updatedAt = Date()
            try store.saveNewsSource(updated)
            reload()
            return true
        } catch {
            errorMessage = "保存新闻源失败"
            return false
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

    private func canSaveContactChange(nextContacts: [Contact]) -> Bool {
        guard !licenseGate.canEnableContacts(nextContacts, license: license),
              let limit = license.enabledContactLimit
        else {
            return true
        }

        let currentEnabledCount = contacts.filter(\.isEnabled).count
        let nextEnabledCount = nextContacts.filter(\.isEnabled).count
        return nextEnabledCount <= limit || nextEnabledCount <= currentEnabledCount
    }
}
