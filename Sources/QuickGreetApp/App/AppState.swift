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
        var monthlyOutreachCount: Int
        var isGeneratingModelGreeting = false
        var generatedByModel = false
        var modelGreetings: [String] = []
        var modelGreetingIndex = -1

        var copied: Bool {
            copiedAt != nil
        }

        var nextBufferedModelGreeting: String? {
            let nextIndex = modelGreetingIndex + 1
            guard modelGreetings.indices.contains(nextIndex) else {
                return nil
            }

            return modelGreetings[nextIndex]
        }
    }

    @ObservationIgnored private let store: any DataStore
    @ObservationIgnored private var picker: ContactPicker
    @ObservationIgnored private let templateEngine: any LocalGreetingGenerating
    @ObservationIgnored private let licenseGate: LicenseGate
    @ObservationIgnored private let licenseKeyValidator: any LicenseKeyValidating
    @ObservationIgnored private let apiKeyStore: any APIKeyStoring
    @ObservationIgnored private let modelProvider: any ModelGreetingProviding
    @ObservationIgnored private let promptBuilder: PromptBuilder
    @ObservationIgnored private let feedFetcher: any FeedFetching
    @ObservationIgnored private var modelPrewarmTasks: Set<UUID> = []

    var cards: [Card] = []
    var contacts: [Contact] = []
    var newsSources: [NewsSource] = []
    var license: LicenseState = .free
    var errorMessage: String?
    var modelConnectionMessage: String?
    var isTestingModelConnection = false
    var isModelConnectionVerified = false
    var apiKey: String = ""
    var modelProviderID: String = ModelProviderPreset.defaultPreset.id
    var modelBaseURL: String = ModelProviderPreset.defaultPreset.baseURL
    var modelName: String = ModelProviderPreset.defaultPreset.defaultModel

    init(
        store: any DataStore,
        picker: ContactPicker,
        templateEngine: any LocalGreetingGenerating,
        licenseGate: LicenseGate,
        licenseKeyValidator: any LicenseKeyValidating = FreeOnlyLicenseKeyValidator(),
        apiKeyStore: any APIKeyStoring,
        modelProvider: any ModelGreetingProviding = DisabledModelGreetingProvider(),
        promptBuilder: PromptBuilder = PromptBuilder(),
        feedFetcher: any FeedFetching = URLSessionFeedFetcher()
    ) {
        self.store = store
        self.picker = picker
        self.templateEngine = templateEngine
        self.licenseGate = licenseGate
        self.licenseKeyValidator = licenseKeyValidator
        self.apiKeyStore = apiKeyStore
        self.modelProvider = modelProvider
        self.promptBuilder = promptBuilder
        self.feedFetcher = feedFetcher
        loadModelSettings()
        loadLicenseSettings()
        reload()
        refreshCards()
    }

    var badgeCount: Int {
        cards.count
    }

    var canUseCSVImportExport: Bool {
        licenseGate.canUseCSVImportExport(license: license)
    }

    func reload() {
        do {
            contacts = try store.fetchContacts()
            newsSources = try seededNewsSourcesIfNeeded()
            apiKey = try readAPIKey(for: modelProviderID, allowLegacyFallback: true) ?? ""
            errorMessage = nil
        } catch {
            errorMessage = "读取本地数据失败"
        }
    }

    func refreshCards() {
        do {
            let logs = try store.fetchInteractionLogs()
            let contentItems = try availableContentItems()
            let picked = picker.pickContacts(from: contacts, logs: logs, now: Date())
            let outreachCounts = monthlyOutreachCounts(from: logs, now: Date())
            cards = picked.enumerated().map { index, contact in
                let content = contentForContact(contact, in: contentItems, offset: index)
                return Card(
                    contact: contact,
                    greeting: templateEngine.generate(contact: contact, content: content),
                    monthlyOutreachCount: outreachCounts[contact.id, default: 0]
                )
            }
            errorMessage = nil
            generateModelGreetingsIfPossible(contentItems: contentItems)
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

                let pipeline = ContentPipeline(filter: SensitiveTopicFilter(), ranker: ContentRanker())
                let tags = contacts.flatMap(\.tags)
                let preparedItems = pipeline.prepare(fetchedItems, tags: tags, now: now)
                let nextItems = preparedItems.isEmpty ? BuiltInNewsSources.fallbackItems(fetchedAt: now) : preparedItems
                try store.replaceContentCache(nextItems)
                refreshCards()
                errorMessage = preparedItems.isEmpty ? "新闻暂未抓到合适内容，已使用内置话题" : nil
            } catch {
                do {
                    try store.replaceContentCache(BuiltInNewsSources.fallbackItems())
                    refreshCards()
                    errorMessage = "新闻刷新失败，已使用内置话题"
                } catch {
                    errorMessage = "新闻刷新失败，已使用本地模板"
                    refreshCards()
                }
            }
        }
    }

    func regenerate(cardID: UUID) {
        guard let index = cards.firstIndex(where: { $0.id == cardID }) else { return }
        guard !cards[index].isGeneratingModelGreeting else {
            errorMessage = "大模型生成中，请稍候再换一句"
            return
        }

        do {
            let contentItems = try availableContentItems()
            if let bufferedGreeting = cards[index].nextBufferedModelGreeting {
                cards[index].modelGreetingIndex += 1
                cards[index].greeting = Greeting(
                    text: bufferedGreeting,
                    link: cards[index].greeting.link,
                    sourceType: cards[index].greeting.sourceType
                )
                cards[index].copiedAt = nil
                cards[index].generatedByModel = true
                topUpModelGreetingsIfPossible(cardID: cardID, contentItems: contentItems)
                try saveRegeneratedInteraction(for: cards[index])
                return
            }

            let previousGreeting = cards[index].greeting.text
            let content = nextContent(after: cards[index].greeting, for: cards[index].contact, in: contentItems)
            cards[index].greeting = templateEngine.generate(contact: cards[index].contact, content: content)
            cards[index].copiedAt = nil
            cards[index].generatedByModel = false
            cards[index].modelGreetings = []
            cards[index].modelGreetingIndex = -1
            generateModelGreetingIfPossible(cardID: cardID, content: content, previousGreeting: previousGreeting)
            try saveRegeneratedInteraction(for: cards[index])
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
            cards[index].monthlyOutreachCount += 1
            errorMessage = nil
        } catch {
            errorMessage = "记录复制动作失败"
        }
    }

    func copyLink(cardID: UUID) {
        guard let index = cards.firstIndex(where: { $0.id == cardID }),
              let link = cards[index].greeting.link
        else {
            errorMessage = "当前问候语没有可复制的链接"
            return
        }

        let card = cards[index]
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(link.absoluteString, forType: .string)

        do {
            try store.saveInteraction(
                InteractionLog(
                    contactID: card.contact.id,
                    action: .copyGreetingWithLink,
                    includedLink: true,
                    contentSourceType: card.greeting.sourceType
                )
            )
            cards[index].copiedAt = Date()
            cards[index].monthlyOutreachCount += 1
            errorMessage = nil
        } catch {
            errorMessage = "记录复制链接动作失败"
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

    @discardableResult
    func importContacts(_ importedContacts: [Contact]) -> Bool {
        guard canUseCSVImportExport else {
            errorMessage = "CSV 导入导出是 Pro 功能，请先升级"
            return false
        }

        guard !importedContacts.isEmpty else {
            errorMessage = "CSV 中没有可导入的联系人"
            return false
        }

        do {
            for contact in importedContacts {
                try store.saveContact(contact)
            }
            reload()
            refreshCards()
            errorMessage = nil
            return true
        } catch {
            errorMessage = "导入联系人失败"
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
    func deleteAllContacts() -> Bool {
        do {
            for contact in contacts {
                try store.deleteContact(id: contact.id)
            }
            reload()
            refreshCards()
            errorMessage = nil
            return true
        } catch {
            errorMessage = "清除联系人失败"
            return false
        }
    }

    @discardableResult
    func renameContactCategory(from oldCategory: String, to newCategory: String) -> Bool {
        let trimmedOldCategory = oldCategory.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNewCategory = newCategory.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedOldCategory.isEmpty,
              !trimmedNewCategory.isEmpty,
              trimmedOldCategory != trimmedNewCategory
        else {
            errorMessage = "分类名称无变化"
            return false
        }

        let matchingContacts = contacts.filter { contact in
            let category = contact.category.trimmingCharacters(in: .whitespacesAndNewlines)
            return category == trimmedOldCategory || (trimmedOldCategory == "未分类" && category.isEmpty)
        }
        guard !matchingContacts.isEmpty else {
            errorMessage = "未找到该分类下的联系人"
            return false
        }

        do {
            for contact in matchingContacts {
                var updated = contact
                updated.category = trimmedNewCategory
                updated.updatedAt = Date()
                try store.saveContact(updated)
            }
            reload()
            refreshCards()
            errorMessage = nil
            return true
        } catch {
            errorMessage = "重命名分类失败"
            return false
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

    func setNewsSourceEnabled(sourceID: UUID, isEnabled: Bool) {
        guard let index = newsSources.firstIndex(where: { $0.id == sourceID }) else { return }

        var updated = newsSources[index]
        updated.isEnabled = isEnabled
        updated.updatedAt = Date()
        newsSources[index] = updated

        do {
            try store.saveNewsSource(updated)
            errorMessage = nil
            refreshCards()
        } catch {
            newsSources[index].isEnabled.toggle()
            errorMessage = "保存新闻源失败"
        }
    }

    func deleteNewsSource(_ source: NewsSource) {
        do {
            try store.deleteNewsSource(id: source.id)
            reload()
            refreshCards()
        } catch {
            errorMessage = "删除新闻源失败"
        }
    }

    func saveAPIKey() {
        do {
            try saveAPIKey(apiKey, for: modelProviderID)
            isModelConnectionVerified = false
            clearModelConnectionVerification()
            modelConnectionMessage = "连接状态：未测试"
            prepareModelGenerationIfConfigured()
            errorMessage = nil
        } catch {
            errorMessage = "保存 API Key 失败"
        }
    }

    func applyModelProviderPreset(_ providerID: String, previousProviderID: String? = nil) {
        let keyProviderID = previousProviderID ?? modelProviderID
        do {
            try saveAPIKey(apiKey, for: keyProviderID)
            apiKey = try readAPIKey(for: providerID, allowLegacyFallback: false) ?? ""
        } catch {
            errorMessage = "切换模型时保存 API Key 失败"
        }

        modelProviderID = providerID
        guard let preset = ModelProviderPreset.preset(id: providerID), !preset.isCustom else {
            updateModelConnectionStatusFromCache()
            return
        }

        modelBaseURL = preset.baseURL
        modelName = preset.defaultModel
        updateModelConnectionStatusFromCache()
    }

    func updateGreeting(cardID: UUID, text: String) {
        guard let index = cards.firstIndex(where: { $0.id == cardID }) else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        cards[index].greeting = Greeting(
            text: trimmed,
            link: cards[index].greeting.link,
            sourceType: cards[index].greeting.sourceType
        )
        cards[index].copiedAt = nil
    }

    func saveModelSettings() {
        let defaults = UserDefaults.standard
        defaults.set(modelProviderID, forKey: ModelSettingsKey.providerID)
        defaults.set(modelBaseURL.trimmingCharacters(in: .whitespacesAndNewlines), forKey: ModelSettingsKey.baseURL)
        defaults.set(modelName.trimmingCharacters(in: .whitespacesAndNewlines), forKey: ModelSettingsKey.modelName)
        modelBaseURL = defaults.string(forKey: ModelSettingsKey.baseURL) ?? modelBaseURL
        modelName = defaults.string(forKey: ModelSettingsKey.modelName) ?? modelName
        isModelConnectionVerified = false
        clearModelConnectionVerification()
        modelConnectionMessage = "连接状态：未测试"
        prepareModelGenerationIfConfigured()
        errorMessage = nil
    }

    func testModelConnection() {
        guard !isTestingModelConnection else { return }

        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedBaseURL = modelBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedModel = modelName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (!currentModelProviderRequiresAPIKey || !trimmedKey.isEmpty),
              !trimmedBaseURL.isEmpty,
              !trimmedModel.isEmpty
        else {
            let missingMessage = currentModelProviderRequiresAPIKey
                ? "请先填写 Base URL、模型名称和 API Key"
                : "请先填写 Base URL 和模型名称"
            modelConnectionMessage = "连接状态：连接失败，\(missingMessage)"
            persistModelConnectionStatus(modelConnectionMessage ?? "", isVerified: false)
            return
        }

        isTestingModelConnection = true
        modelConnectionMessage = "连接状态：正在测试..."
        let request = ModelGreetingRequest(
            prompt: "请只回复：连接成功。",
            apiKey: trimmedKey,
            baseURL: trimmedBaseURL,
            model: trimmedModel
        )

        Task {
            do {
                let response = try await modelProvider.generateGreeting(request: request)
                let trimmedResponse = response.trimmingCharacters(in: .whitespacesAndNewlines)
                modelConnectionMessage = trimmedResponse.isEmpty ? "连接状态：连接失败，模型返回为空" : "连接状态：连接成功"
                isModelConnectionVerified = !trimmedResponse.isEmpty
                persistModelConnectionStatus(modelConnectionMessage ?? "", isVerified: isModelConnectionVerified)
                if isModelConnectionVerified {
                    do {
                        generateModelGreetingsIfPossible(contentItems: try availableContentItems())
                    } catch {
                        errorMessage = "模型连接成功，但重新生成当前卡片失败"
                    }
                }
                errorMessage = nil
            } catch {
                isModelConnectionVerified = false
                modelConnectionMessage = modelConnectionFailureMessage(for: error)
                persistModelConnectionStatus(modelConnectionMessage ?? "", isVerified: false)
            }
            isTestingModelConnection = false
        }
    }

    @discardableResult
    func applyLicenseKey(_ key: String) -> Bool {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        let now = Date()
        guard let validatedLicense = licenseKeyValidator.licenseState(for: trimmed, checkedAt: now) else {
            errorMessage = "密钥无效，请检查后重试"
            return false
        }

        license = validatedLicense
        saveLicenseSettings(key: trimmed, verifiedAt: now)
        errorMessage = nil
        return true
    }

    private func availableContentItems() throws -> [ContentItem] {
        let cached = try store.fetchContentCache()
        let enabledSourceNames = enabledNewsSourceNames()
        let currentItems = cached.filter { item in
            guard item.sourceType == .news else { return true }
            return enabledSourceNames.contains(item.sourceName)
        }

        return currentItems.isEmpty ? BuiltInNewsSources.fallbackItems() : currentItems
    }

    private func contentForContact(_ contact: Contact, in items: [ContentItem], offset: Int) -> ContentItem? {
        guard !items.isEmpty else { return nil }

        let ranked = items.sorted { lhs, rhs in
            contentScore(lhs, for: contact) > contentScore(rhs, for: contact)
        }
        return ranked[offset % ranked.count]
    }

    private func nextContent(after greeting: Greeting, for contact: Contact, in items: [ContentItem]) -> ContentItem? {
        guard !items.isEmpty else { return nil }

        let ranked = items.sorted { lhs, rhs in
            contentScore(lhs, for: contact) > contentScore(rhs, for: contact)
        }
        guard let currentIndex = ranked.firstIndex(where: { item in
            item.sourceURL == greeting.link
                && item.sourceType == greeting.sourceType
                && greeting.text.contains(item.title)
        }) ?? ranked.firstIndex(where: { item in
            item.sourceURL == greeting.link && item.sourceType == greeting.sourceType
        }) else {
            return ranked.first
        }

        return ranked[(currentIndex + 1) % ranked.count]
    }

    private func contentScore(_ item: ContentItem, for contact: Contact) -> Int {
        let text = "\(item.title) \(item.summary)".lowercased()
        let tagScore = contact.tags.reduce(0) { score, tag in
            let normalizedTag = tag.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            return normalizedTag.isEmpty || !text.contains(normalizedTag) ? score : score + 10
        }
        let topicScore: Int = switch item.topic {
        case .ai:
            contact.tags.contains { $0.localizedCaseInsensitiveContains("AI") } ? 6 : 3
        case .technology:
            contact.tags.contains { $0.contains("科技") || $0.localizedCaseInsensitiveContains("tech") } ? 6 : 2
        case .medicalHealth:
            contact.tags.contains { $0.contains("健康") || $0.contains("医疗") || $0.localizedCaseInsensitiveContains("health") } ? 6 : 2
        case .generalFallback:
            1
        }
        return tagScore + topicScore
    }

    private func generateModelGreetingsIfPossible(contentItems: [ContentItem]) {
        for (index, card) in cards.enumerated() {
            let content = contentForContact(card.contact, in: contentItems, offset: index)
            prewarmModelGreetingsIfPossible(cardID: card.id, content: content)
        }
    }

    func prepareModelGenerationIfConfigured() {
        guard hasUsableModelConfiguration() else {
            return
        }

        do {
            generateModelGreetingsIfPossible(contentItems: try availableContentItems())
        } catch {
            errorMessage = "模型配置已保存，但生成准备失败"
        }
    }

    private func generateModelGreetingIfPossible(
        cardID: UUID,
        content: ContentItem?,
        previousGreeting: String? = nil
    ) {
        guard let content,
              let index = cards.firstIndex(where: { $0.id == cardID }),
              let request = modelGreetingRequest(
                contact: cards[index].contact,
                content: content,
                previousGreeting: previousGreeting
              )
        else {
            return
        }

        cards[index].isGeneratingModelGreeting = true
        Task {
            do {
                let text = try await modelProvider.generateGreeting(request: request)
                guard let currentIndex = cards.firstIndex(where: { $0.id == cardID }) else { return }
                cards[currentIndex].isGeneratingModelGreeting = false
                guard cards[currentIndex].greeting.link == content.sourceURL,
                      cards[currentIndex].greeting.sourceType == content.sourceType
                else {
                    return
                }
                cards[currentIndex].greeting = Greeting(text: text, link: content.sourceURL, sourceType: content.sourceType)
                cards[currentIndex].copiedAt = nil
                cards[currentIndex].generatedByModel = true
                cards[currentIndex].modelGreetings.append(text)
                cards[currentIndex].modelGreetingIndex = max(cards[currentIndex].modelGreetingIndex, 0)
                errorMessage = nil
            } catch {
                if let currentIndex = cards.firstIndex(where: { $0.id == cardID }) {
                    cards[currentIndex].isGeneratingModelGreeting = false
                    cards[currentIndex].generatedByModel = false
                }
                errorMessage = "模型生成失败，已使用本地模板"
            }
        }
    }

    private func prewarmModelGreetingsIfPossible(cardID: UUID, content: ContentItem?, targetCount: Int = 5) {
        guard let content,
              !modelPrewarmTasks.contains(cardID),
              let index = cards.firstIndex(where: { $0.id == cardID }),
              cards[index].modelGreetings.count < targetCount,
              modelGreetingRequest(contact: cards[index].contact, content: content) != nil
        else {
            return
        }

        modelPrewarmTasks.insert(cardID)
        cards[index].isGeneratingModelGreeting = true

        Task {
            var previousGreeting = cards.first(where: { $0.id == cardID })?.greeting.text

            while let currentIndex = cards.firstIndex(where: { $0.id == cardID }),
                  cards[currentIndex].modelGreetings.count < targetCount,
                  let request = modelGreetingRequest(
                    contact: cards[currentIndex].contact,
                    content: content,
                    previousGreeting: previousGreeting
                  ) {
                do {
                    let text = try await modelProvider.generateGreeting(request: request)
                    guard let updateIndex = cards.firstIndex(where: { $0.id == cardID }) else { break }
                    if !cards[updateIndex].modelGreetings.contains(text) {
                        cards[updateIndex].modelGreetings.append(text)
                    }
                    previousGreeting = text

                    if !cards[updateIndex].generatedByModel {
                        cards[updateIndex].greeting = Greeting(
                            text: text,
                            link: content.sourceURL,
                            sourceType: content.sourceType
                        )
                        cards[updateIndex].generatedByModel = true
                        cards[updateIndex].modelGreetingIndex = 0
                        cards[updateIndex].copiedAt = nil
                    }
                } catch {
                    break
                }
            }

            if let currentIndex = cards.firstIndex(where: { $0.id == cardID }) {
                cards[currentIndex].isGeneratingModelGreeting = false
            }
            modelPrewarmTasks.remove(cardID)
        }
    }

    private func topUpModelGreetingsIfPossible(cardID: UUID, contentItems: [ContentItem]) {
        guard let index = cards.firstIndex(where: { $0.id == cardID }),
              let content = currentContent(for: cards[index].greeting, in: contentItems)
        else {
            return
        }

        prewarmModelGreetingsIfPossible(cardID: cardID, content: content)
    }

    private func modelGreetingRequest(
        contact: Contact?,
        content: ContentItem?,
        previousGreeting: String? = nil
    ) -> ModelGreetingRequest? {
        guard let contact,
              let content
        else {
            return nil
        }

        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedBaseURL = modelBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedModel = modelName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (!currentModelProviderRequiresAPIKey || !trimmedKey.isEmpty),
              !trimmedBaseURL.isEmpty,
              !trimmedModel.isEmpty
        else {
            return nil
        }

        let prompt = promptBuilder.buildPrompt(
            contact: contact.anonymizedContext,
            contentTitle: content.title,
            contentSummary: content.summary,
            previousGreeting: previousGreeting,
            variationToken: UUID().uuidString
        )
        return ModelGreetingRequest(
            prompt: prompt,
            apiKey: trimmedKey,
            baseURL: trimmedBaseURL,
            model: trimmedModel
        )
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

    private func hasUsableModelConfiguration() -> Bool {
        (!currentModelProviderRequiresAPIKey || !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            && !modelBaseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !modelName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func loadModelSettings() {
        let defaults = UserDefaults.standard
        modelProviderID = defaults.string(forKey: ModelSettingsKey.providerID) ?? ModelProviderPreset.defaultPreset.id
        modelBaseURL = defaults.string(forKey: ModelSettingsKey.baseURL) ?? ModelProviderPreset.defaultPreset.baseURL
        modelName = defaults.string(forKey: ModelSettingsKey.modelName) ?? ModelProviderPreset.defaultPreset.defaultModel
        if modelProviderID == ModelProviderPreset.miniMax.id,
           modelBaseURL.trimmingCharacters(in: .whitespacesAndNewlines) == "https://api.minimax.io/v1" {
            modelBaseURL = ModelProviderPreset.miniMax.baseURL
        }
        updateModelConnectionStatusFromCache()
    }

    private func readAPIKey(for providerID: String, allowLegacyFallback: Bool) throws -> String? {
        if let key = try apiKeyStore.readAPIKey(account: apiKeyAccount(for: providerID)) {
            return key
        }

        guard allowLegacyFallback,
              ModelProviderPreset.preset(id: providerID)?.requiresAPIKey ?? true
        else {
            return nil
        }

        return try apiKeyStore.readAPIKey()
    }

    private func saveAPIKey(_ key: String, for providerID: String) throws {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            try apiKeyStore.deleteAPIKey(account: apiKeyAccount(for: providerID))
        } else {
            try apiKeyStore.saveAPIKey(trimmed, account: apiKeyAccount(for: providerID))
        }
        apiKey = trimmed
    }

    private func apiKeyAccount(for providerID: String) -> String {
        "model-api-key.\(providerID)"
    }

    private func loadLicenseSettings() {
        let defaults = UserDefaults.standard
        guard let key = defaults.string(forKey: LicenseSettingsKey.key),
              let validatedLicense = licenseKeyValidator.licenseState(for: key, checkedAt: Date())
        else {
            license = .free
            return
        }

        license = validatedLicense
    }

    private func saveLicenseSettings(key: String, verifiedAt: Date) {
        let defaults = UserDefaults.standard
        defaults.set(key, forKey: LicenseSettingsKey.key)
        defaults.set(verifiedAt, forKey: LicenseSettingsKey.verifiedAt)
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

    private func enabledNewsSourceNames() -> Set<String> {
        let enabled = newsSources.isEmpty ? BuiltInNewsSources.defaults : newsSources.filter(\.isEnabled)
        return Set(enabled.map(\.name))
    }

    private func currentContent(for greeting: Greeting, in items: [ContentItem]) -> ContentItem? {
        guard let link = greeting.link else {
            return nil
        }

        return items.first { item in
            item.sourceURL == link && item.sourceType == greeting.sourceType
        }
    }

    private func monthlyOutreachCounts(from logs: [InteractionLog], now: Date) -> [UUID: Int] {
        let calendar = Calendar.current
        return logs.reduce(into: [UUID: Int]()) { counts, log in
            guard log.action.countsAsOutreach,
                  calendar.isDate(log.timestamp, equalTo: now, toGranularity: .month)
            else {
                return
            }

            counts[log.contactID, default: 0] += 1
        }
    }

    private func saveRegeneratedInteraction(for card: Card) throws {
        try store.saveInteraction(
            InteractionLog(
                contactID: card.contact.id,
                action: .regenerated,
                includedLink: false,
                contentSourceType: card.greeting.sourceType
            )
        )
    }

    private func modelSettingsSignature() -> String {
        [
            modelProviderID,
            modelBaseURL.trimmingCharacters(in: .whitespacesAndNewlines),
            modelName.trimmingCharacters(in: .whitespacesAndNewlines)
        ].joined(separator: "\n")
    }

    private func persistModelConnectionStatus(_ message: String, isVerified: Bool) {
        let defaults = UserDefaults.standard
        defaults.set(modelSettingsSignature(), forKey: modelConnectionSignatureKey(for: modelProviderID))
        defaults.set(message, forKey: modelConnectionMessageKey(for: modelProviderID))
        defaults.set(isVerified, forKey: modelConnectionVerifiedKey(for: modelProviderID))
    }

    private func clearModelConnectionVerification() {
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: modelConnectionSignatureKey(for: modelProviderID))
        defaults.removeObject(forKey: modelConnectionMessageKey(for: modelProviderID))
        defaults.removeObject(forKey: modelConnectionVerifiedKey(for: modelProviderID))
        defaults.removeObject(forKey: ModelSettingsKey.verifiedSignature)
    }

    private func updateModelConnectionStatusFromCache() {
        let defaults = UserDefaults.standard
        guard defaults.string(forKey: modelConnectionSignatureKey(for: modelProviderID)) == modelSettingsSignature() else {
            isModelConnectionVerified = false
            modelConnectionMessage = "连接状态：未测试"
            return
        }

        isModelConnectionVerified = defaults.bool(forKey: modelConnectionVerifiedKey(for: modelProviderID))
        modelConnectionMessage = defaults.string(forKey: modelConnectionMessageKey(for: modelProviderID)) ?? "连接状态：未测试"
    }

    private func modelConnectionSignatureKey(for providerID: String) -> String {
        "\(ModelSettingsKey.connectionSignaturePrefix).\(providerID)"
    }

    private func modelConnectionMessageKey(for providerID: String) -> String {
        "\(ModelSettingsKey.connectionMessagePrefix).\(providerID)"
    }

    private func modelConnectionVerifiedKey(for providerID: String) -> String {
        "\(ModelSettingsKey.connectionVerifiedPrefix).\(providerID)"
    }

    private func modelConnectionFailureMessage(for error: Error) -> String {
        if let providerError = error as? ModelGreetingProviderError {
            switch providerError {
            case .disabled:
                return "连接状态：连接失败，模型服务未启用"
            case .invalidConfiguration:
                return "连接状态：连接失败，Base URL 格式不正确"
            case .requestFailed(let statusCode):
                return "连接状态：连接失败，服务返回 HTTP \(statusCode)"
            case .requestFailedWithMessage(let statusCode, let message):
                return "连接状态：连接失败，HTTP \(statusCode)，\(message)"
            case .emptyResponse:
                return "连接状态：连接失败，模型返回为空或格式不符合要求"
            }
        }

        if let urlError = error as? URLError {
            return "连接状态：连接失败，\(urlError.localizedDescription)"
        }

        if error is DecodingError {
            return "连接状态：连接失败，服务返回内容无法解析"
        }

        return "连接状态：连接失败，\(error.localizedDescription)"
    }

    private var currentModelProviderRequiresAPIKey: Bool {
        ModelProviderPreset.preset(id: modelProviderID)?.requiresAPIKey ?? true
    }
}

enum ModelProviderPreset: String, CaseIterable, Identifiable {
    case openRouterFree
    case openAI
    case deepSeek
    case miniMax
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .openRouterFree:
            return "OpenRouter Free"
        case .openAI:
            return "OpenAI"
        case .deepSeek:
            return "DeepSeek"
        case .miniMax:
            return "MiniMax"
        case .custom:
            return "自定义"
        }
    }

    var baseURL: String {
        switch self {
        case .openRouterFree:
            return "https://openrouter.ai/api/v1"
        case .openAI:
            return "https://api.openai.com/v1"
        case .deepSeek:
            return "https://api.deepseek.com/v1"
        case .miniMax:
            return "https://api.minimaxi.com/v1"
        case .custom:
            return ""
        }
    }

    var defaultModel: String {
        switch self {
        case .openRouterFree:
            return "openrouter/free"
        case .openAI:
            return "gpt-5-mini"
        case .deepSeek:
            return "deepseek-chat"
        case .miniMax:
            return "MiniMax-M2.7"
        case .custom:
            return ""
        }
    }

    var isCustom: Bool {
        self == .custom
    }

    var requiresAPIKey: Bool {
        self != .openRouterFree
    }

    static var defaultPreset: ModelProviderPreset {
        .openRouterFree
    }

    static func preset(id: String) -> ModelProviderPreset? {
        allCases.first { $0.id == id }
    }
}

private enum ModelSettingsKey {
    static let providerID = "model.providerID"
    static let baseURL = "model.baseURL"
    static let modelName = "model.name"
    static let verifiedSignature = "model.verifiedSignature"
    static let connectionSignaturePrefix = "model.connection.signature"
    static let connectionMessagePrefix = "model.connection.message"
    static let connectionVerifiedPrefix = "model.connection.verified"
}

private enum LicenseSettingsKey {
    static let key = "license.key"
    static let verifiedAt = "license.verifiedAt"
}
