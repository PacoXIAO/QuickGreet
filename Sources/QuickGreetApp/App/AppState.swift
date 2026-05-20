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
    var modelProviderID: String = ModelProviderPreset.openAI.id
    var modelBaseURL: String = ModelProviderPreset.openAI.baseURL
    var modelName: String = ModelProviderPreset.openAI.defaultModel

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
        loadModelSettings()
        reload()
        refreshCards()
    }

    var badgeCount: Int {
        cards.count
    }

    func reload() {
        do {
            contacts = try store.fetchContacts()
            newsSources = try seededNewsSourcesIfNeeded()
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

    func applyModelProviderPreset(_ providerID: String) {
        modelProviderID = providerID
        guard let preset = ModelProviderPreset.preset(id: providerID), !preset.isCustom else {
            return
        }

        modelBaseURL = preset.baseURL
        modelName = preset.defaultModel
    }

    func saveModelSettings() {
        let defaults = UserDefaults.standard
        defaults.set(modelProviderID, forKey: ModelSettingsKey.providerID)
        defaults.set(modelBaseURL.trimmingCharacters(in: .whitespacesAndNewlines), forKey: ModelSettingsKey.baseURL)
        defaults.set(modelName.trimmingCharacters(in: .whitespacesAndNewlines), forKey: ModelSettingsKey.modelName)
        modelBaseURL = defaults.string(forKey: ModelSettingsKey.baseURL) ?? modelBaseURL
        modelName = defaults.string(forKey: ModelSettingsKey.modelName) ?? modelName
        errorMessage = nil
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

    private func loadModelSettings() {
        let defaults = UserDefaults.standard
        modelProviderID = defaults.string(forKey: ModelSettingsKey.providerID) ?? ModelProviderPreset.openAI.id
        modelBaseURL = defaults.string(forKey: ModelSettingsKey.baseURL) ?? ModelProviderPreset.openAI.baseURL
        modelName = defaults.string(forKey: ModelSettingsKey.modelName) ?? ModelProviderPreset.openAI.defaultModel
    }

    private func seededNewsSourcesIfNeeded() throws -> [NewsSource] {
        let storedSources = try store.fetchNewsSources()
        let storedURLs = Set(storedSources.map { normalizedURLString($0.url) })
        let missingDefaults = BuiltInNewsSources.defaults.filter { !storedURLs.contains(normalizedURLString($0.url)) }
        guard !missingDefaults.isEmpty else {
            return storedSources
        }

        for source in missingDefaults {
            try store.saveNewsSource(source)
        }
        return try store.fetchNewsSources()
    }

    private func normalizedURLString(_ url: URL) -> String {
        url.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/")).lowercased()
    }
}

enum ModelProviderPreset: String, CaseIterable, Identifiable {
    case openAI
    case deepSeek
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .openAI:
            return "OpenAI"
        case .deepSeek:
            return "DeepSeek"
        case .custom:
            return "自定义"
        }
    }

    var baseURL: String {
        switch self {
        case .openAI:
            return "https://api.openai.com/v1"
        case .deepSeek:
            return "https://api.deepseek.com/v1"
        case .custom:
            return ""
        }
    }

    var defaultModel: String {
        switch self {
        case .openAI:
            return "gpt-5-mini"
        case .deepSeek:
            return "deepseek-chat"
        case .custom:
            return ""
        }
    }

    var isCustom: Bool {
        self == .custom
    }

    static func preset(id: String) -> ModelProviderPreset? {
        allCases.first { $0.id == id }
    }
}

private enum ModelSettingsKey {
    static let providerID = "model.providerID"
    static let baseURL = "model.baseURL"
    static let modelName = "model.name"
}
