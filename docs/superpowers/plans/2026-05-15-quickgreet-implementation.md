# QuickGreet Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a first-version native macOS menu bar app that stores contacts locally, randomly recommends contacts, generates copyable greeting messages, supports RSS/news context, and keeps privacy-sensitive data on device.

**Architecture:** Implement testable business logic in `QuickGreetCore`, then connect it to a SwiftUI macOS menu bar executable in `QuickGreetApp`. Keep model generation, news providers, licensing, persistence, and secrets behind protocols so the first version can run locally while leaving room for future server-side proxying and App Store distribution.

**Tech Stack:** Swift 5.9+, Swift Package Manager, SwiftUI, AppKit, SwiftData, XCTest, URLSession, Keychain Services, StoreKit-compatible license abstraction.

---

## Scope Check

The approved spec covers several subsystems. This plan implements the first shippable local-first vertical slice:

- Core data types
- Contact picker
- Greeting generation with local fallback and anonymized model request construction
- RSS/public-source content pipeline
- CSV import/export gated by license state
- Keychain API key storage
- SwiftData persistence
- SwiftUI menu bar popover and settings window
- Copy logging and lightweight badge count

This plan creates abstractions for Paddle/StoreKit licensing and model providers, but does not integrate a real Paddle checkout, App Store product, remote database, user account, cloud sync, search API, or server-side model proxy.

## File Structure

Create this structure:

```text
Package.swift
Sources/
  QuickGreetApp/
    QuickGreetApp.swift
    App/AppState.swift
    App/Bootstrap.swift
    Views/MenuBarPopoverView.swift
    Views/ContactCardView.swift
    Views/SettingsView.swift
    Views/ContactEditorView.swift
    Views/NewsSourceEditorView.swift
  QuickGreetCore/
    Models/Contact.swift
    Models/CategoryProfile.swift
    Models/NewsSource.swift
    Models/ContentItem.swift
    Models/InteractionLog.swift
    Models/LicenseState.swift
    Selection/ContactPicker.swift
    Greeting/GreetingEngine.swift
    Greeting/LocalTemplateEngine.swift
    Greeting/PromptBuilder.swift
    Content/SensitiveTopicFilter.swift
    Content/ContentRanker.swift
    Content/RSSFeedParser.swift
    Content/ContentPipeline.swift
    CSV/ContactCSVCodec.swift
    Licensing/LicenseGate.swift
    Secrets/APIKeyStore.swift
    Persistence/DataStore.swift
    Persistence/SwiftDataModels.swift
    Persistence/SwiftDataStore.swift
Tests/
  QuickGreetCoreTests/
    ContactPickerTests.swift
    GreetingEngineTests.swift
    PromptBuilderTests.swift
    SensitiveTopicFilterTests.swift
    ContactCSVCodecTests.swift
    LicenseGateTests.swift
    RSSFeedParserTests.swift
    SwiftDataStoreTests.swift
```

Boundary rules:

- `QuickGreetCore` contains no SwiftUI views.
- UI reads and mutates state through `AppState`.
- `AppState` depends on protocols, not concrete network/model/license implementations.
- SwiftData models stay in persistence files; UI and core logic use plain Swift structs.
- Tests target `QuickGreetCore` first. UI is verified by running the app and checking compile behavior.

---

### Task 1: Scaffold Swift Package

**Files:**
- Create: `Package.swift`
- Create: `Sources/QuickGreetCore/Models/Contact.swift`
- Create: `Sources/QuickGreetApp/QuickGreetApp.swift`
- Create: `Tests/QuickGreetCoreTests/ContactPickerTests.swift`

- [ ] **Step 1: Create the package manifest**

Add `Package.swift`:

```swift
// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "QuickGreet",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "QuickGreetCore", targets: ["QuickGreetCore"]),
        .executable(name: "QuickGreetApp", targets: ["QuickGreetApp"])
    ],
    targets: [
        .target(
            name: "QuickGreetCore",
            path: "Sources/QuickGreetCore"
        ),
        .executableTarget(
            name: "QuickGreetApp",
            dependencies: ["QuickGreetCore"],
            path: "Sources/QuickGreetApp"
        ),
        .testTarget(
            name: "QuickGreetCoreTests",
            dependencies: ["QuickGreetCore"],
            path: "Tests/QuickGreetCoreTests"
        )
    ]
)
```

- [ ] **Step 2: Add a minimal core type**

Add `Sources/QuickGreetCore/Models/Contact.swift`:

```swift
import Foundation

public struct Contact: Identifiable, Equatable, Codable, Sendable {
    public var id: UUID
    public var fullName: String
    public var surname: String
    public var category: String
    public var tags: [String]
    public var weight: Int
    public var languageCode: String
    public var notes: String
    public var isEnabled: Bool
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        fullName: String,
        surname: String,
        category: String,
        tags: [String],
        weight: Int,
        languageCode: String = "zh-Hans",
        notes: String = "",
        isEnabled: Bool = true,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.fullName = fullName
        self.surname = surname
        self.category = category
        self.tags = tags
        self.weight = min(max(weight, 1), 10)
        self.languageCode = languageCode
        self.notes = notes
        self.isEnabled = isEnabled
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
```

- [ ] **Step 3: Add a minimal app shell**

Add `Sources/QuickGreetApp/QuickGreetApp.swift`:

```swift
import SwiftUI
import QuickGreetCore

@main
struct QuickGreetApp: App {
    var body: some Scene {
        MenuBarExtra("QuickGreet", systemImage: "sparkles") {
            Text("QuickGreet is starting")
                .padding()
        }
        .menuBarExtraStyle(.window)
    }
}
```

- [ ] **Step 4: Add a compile smoke test**

Add `Tests/QuickGreetCoreTests/ContactPickerTests.swift`:

```swift
import XCTest
@testable import QuickGreetCore

final class ContactPickerTests: XCTestCase {
    func testContactClampsWeightIntoSupportedRange() {
        let low = Contact(fullName: "张三", surname: "张", category: "朋友", tags: [], weight: -3)
        let high = Contact(fullName: "李四", surname: "李", category: "同事", tags: [], weight: 99)

        XCTAssertEqual(low.weight, 1)
        XCTAssertEqual(high.weight, 10)
    }
}
```

- [ ] **Step 5: Run tests**

Run:

```bash
swift test
```

Expected: `ContactPickerTests.testContactClampsWeightIntoSupportedRange` passes.

- [ ] **Step 6: Commit**

```bash
git add Package.swift Sources Tests
git commit -m "chore: scaffold QuickGreet Swift package"
```

---

### Task 2: Add Core Models

**Files:**
- Modify: `Sources/QuickGreetCore/Models/Contact.swift`
- Create: `Sources/QuickGreetCore/Models/CategoryProfile.swift`
- Create: `Sources/QuickGreetCore/Models/NewsSource.swift`
- Create: `Sources/QuickGreetCore/Models/ContentItem.swift`
- Create: `Sources/QuickGreetCore/Models/InteractionLog.swift`
- Create: `Sources/QuickGreetCore/Models/LicenseState.swift`
- Create: `Tests/QuickGreetCoreTests/ModelTests.swift`

- [ ] **Step 1: Add failing model behavior tests**

Create `Tests/QuickGreetCoreTests/ModelTests.swift`:

```swift
import XCTest
@testable import QuickGreetCore

final class ModelTests: XCTestCase {
    func testContactExposesAnonymizedContextWithoutFullNameOrNotes() {
        let contact = Contact(
            fullName: "张小明",
            surname: "张",
            category: "客户",
            tags: ["AI", "医疗健康"],
            weight: 8,
            notes: "正在谈一个很私密的项目"
        )

        let context = contact.anonymizedContext

        XCTAssertEqual(context.surname, "张")
        XCTAssertEqual(context.category, "客户")
        XCTAssertEqual(context.tags, ["AI", "医疗健康"])
        XCTAssertEqual(context.languageCode, "zh-Hans")
        XCTAssertFalse(String(describing: context).contains("张小明"))
        XCTAssertFalse(String(describing: context).contains("私密"))
    }

    func testInteractionLogMarksCopyActionsAsOutreach() {
        XCTAssertTrue(InteractionAction.copyGreeting.countsAsOutreach)
        XCTAssertTrue(InteractionAction.copyGreetingWithLink.countsAsOutreach)
        XCTAssertFalse(InteractionAction.shown.countsAsOutreach)
        XCTAssertFalse(InteractionAction.regenerated.countsAsOutreach)
    }

    func testFreeLicenseLimitsEnabledContactsToTen() {
        XCTAssertEqual(LicenseState.free.enabledContactLimit, 10)
        XCTAssertNil(LicenseState.pro.enabledContactLimit)
    }
}
```

- [ ] **Step 2: Run tests to verify failure**

Run:

```bash
swift test --filter ModelTests
```

Expected: FAIL because `anonymizedContext`, `InteractionAction`, and `LicenseState` do not exist.

- [ ] **Step 3: Implement category profiles**

Create `Sources/QuickGreetCore/Models/CategoryProfile.swift`:

```swift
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
```

- [ ] **Step 4: Implement content and source models**

Create `Sources/QuickGreetCore/Models/NewsSource.swift`:

```swift
import Foundation

public enum NewsTopic: String, Codable, CaseIterable, Sendable {
    case ai
    case technology
    case medicalHealth
    case generalFallback
}

public struct NewsSource: Identifiable, Equatable, Codable, Sendable {
    public var id: UUID
    public var name: String
    public var url: URL
    public var topic: NewsTopic
    public var isEnabled: Bool
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        url: URL,
        topic: NewsTopic,
        isEnabled: Bool = true,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.url = url
        self.topic = topic
        self.isEnabled = isEnabled
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
```

Create `Sources/QuickGreetCore/Models/ContentItem.swift`:

```swift
import Foundation

public enum ContentSourceType: String, Codable, CaseIterable, Sendable {
    case news
    case holiday
    case todayInHistory
    case googleDoodle
    case localTemplate
    case genericFallback
}

public struct ContentItem: Identifiable, Equatable, Codable, Sendable {
    public var id: UUID
    public var title: String
    public var summary: String
    public var sourceName: String
    public var sourceURL: URL?
    public var topic: NewsTopic
    public var sourceType: ContentSourceType
    public var publishedAt: Date?
    public var fetchedAt: Date
    public var expiresAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        summary: String,
        sourceName: String,
        sourceURL: URL?,
        topic: NewsTopic,
        sourceType: ContentSourceType,
        publishedAt: Date?,
        fetchedAt: Date,
        expiresAt: Date
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.sourceName = sourceName
        self.sourceURL = sourceURL
        self.topic = topic
        self.sourceType = sourceType
        self.publishedAt = publishedAt
        self.fetchedAt = fetchedAt
        self.expiresAt = expiresAt
    }
}
```

- [ ] **Step 5: Implement interaction and license models**

Create `Sources/QuickGreetCore/Models/InteractionLog.swift`:

```swift
import Foundation

public enum InteractionAction: String, Codable, CaseIterable, Sendable {
    case shown
    case copyGreeting
    case copyGreetingWithLink
    case regenerated

    public var countsAsOutreach: Bool {
        self == .copyGreeting || self == .copyGreetingWithLink
    }
}

public struct InteractionLog: Identifiable, Equatable, Codable, Sendable {
    public var id: UUID
    public var contactID: UUID
    public var action: InteractionAction
    public var timestamp: Date
    public var includedLink: Bool
    public var contentSourceType: ContentSourceType

    public init(
        id: UUID = UUID(),
        contactID: UUID,
        action: InteractionAction,
        timestamp: Date = Date(),
        includedLink: Bool,
        contentSourceType: ContentSourceType
    ) {
        self.id = id
        self.contactID = contactID
        self.action = action
        self.timestamp = timestamp
        self.includedLink = includedLink
        self.contentSourceType = contentSourceType
    }
}
```

Create `Sources/QuickGreetCore/Models/LicenseState.swift`:

```swift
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
```

- [ ] **Step 6: Add anonymized contact context**

Modify `Sources/QuickGreetCore/Models/Contact.swift`:

```swift
import Foundation

public struct AnonymizedContactContext: Equatable, Codable, Sendable {
    public var surname: String
    public var category: String
    public var tags: [String]
    public var languageCode: String
}

public struct Contact: Identifiable, Equatable, Codable, Sendable {
    public var id: UUID
    public var fullName: String
    public var surname: String
    public var category: String
    public var tags: [String]
    public var weight: Int
    public var languageCode: String
    public var notes: String
    public var isEnabled: Bool
    public var createdAt: Date
    public var updatedAt: Date

    public var anonymizedContext: AnonymizedContactContext {
        AnonymizedContactContext(
            surname: surname,
            category: category,
            tags: tags,
            languageCode: languageCode
        )
    }

    public init(
        id: UUID = UUID(),
        fullName: String,
        surname: String,
        category: String,
        tags: [String],
        weight: Int,
        languageCode: String = "zh-Hans",
        notes: String = "",
        isEnabled: Bool = true,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.fullName = fullName
        self.surname = surname
        self.category = category
        self.tags = tags
        self.weight = min(max(weight, 1), 10)
        self.languageCode = languageCode
        self.notes = notes
        self.isEnabled = isEnabled
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
```

- [ ] **Step 7: Run tests**

Run:

```bash
swift test --filter ModelTests
```

Expected: PASS.

- [ ] **Step 8: Run all tests and commit**

```bash
swift test
git add Sources/QuickGreetCore/Models Tests/QuickGreetCoreTests
git commit -m "feat: add QuickGreet core models"
```

---

### Task 3: Implement Coverage-Aware Contact Picker

**Files:**
- Create: `Sources/QuickGreetCore/Selection/ContactPicker.swift`
- Modify: `Tests/QuickGreetCoreTests/ContactPickerTests.swift`

- [ ] **Step 1: Replace picker tests with selection behavior**

Replace `Tests/QuickGreetCoreTests/ContactPickerTests.swift`:

```swift
import XCTest
@testable import QuickGreetCore

final class ContactPickerTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_777_800_000)

    func testPickerExcludesDisabledContacts() {
        let enabled = makeContact(name: "张三", weight: 5, enabled: true)
        let disabled = makeContact(name: "李四", weight: 10, enabled: false)
        let picker = ContactPicker(random: SeededRandomNumberGenerator(seed: 42))

        let result = picker.pickContacts(
            from: [enabled, disabled],
            logs: [],
            now: now,
            countRange: 5...5
        )

        XCTAssertEqual(result.map(\.id), [enabled.id])
    }

    func testPickerPrioritizesContactsNotCopiedThisMonth() {
        let copiedThisMonth = makeContact(name: "张三", weight: 10, enabled: true)
        let notCopied = makeContact(name: "李四", weight: 1, enabled: true)
        let logs = [
            InteractionLog(
                contactID: copiedThisMonth.id,
                action: .copyGreeting,
                timestamp: now,
                includedLink: false,
                contentSourceType: .news
            )
        ]
        let picker = ContactPicker(random: SeededRandomNumberGenerator(seed: 1))

        let result = picker.pickContacts(
            from: [copiedThisMonth, notCopied],
            logs: logs,
            now: now,
            countRange: 1...1
        )

        XCTAssertEqual(result.map(\.id), [notCopied.id])
    }

    func testRecentCopiedContactIsDownweightedWhenAlternativesExist() {
        let recent = makeContact(name: "张三", weight: 10, enabled: true)
        let alternative = makeContact(name: "李四", weight: 5, enabled: true)
        let logs = [
            InteractionLog(
                contactID: recent.id,
                action: .copyGreetingWithLink,
                timestamp: now.addingTimeInterval(-60 * 60),
                includedLink: true,
                contentSourceType: .news
            )
        ]
        let picker = ContactPicker(random: SeededRandomNumberGenerator(seed: 5))

        let result = picker.pickContacts(
            from: [recent, alternative],
            logs: logs,
            now: now,
            countRange: 1...1
        )

        XCTAssertEqual(result.map(\.id), [alternative.id])
    }

    private func makeContact(name: String, weight: Int, enabled: Bool) -> Contact {
        Contact(
            id: UUID(),
            fullName: name,
            surname: String(name.prefix(1)),
            category: "朋友",
            tags: ["AI"],
            weight: weight,
            isEnabled: enabled,
            createdAt: now,
            updatedAt: now
        )
    }
}
```

- [ ] **Step 2: Run tests to verify failure**

Run:

```bash
swift test --filter ContactPickerTests
```

Expected: FAIL because `ContactPicker` and `SeededRandomNumberGenerator` do not exist.

- [ ] **Step 3: Implement picker**

Create `Sources/QuickGreetCore/Selection/ContactPicker.swift`:

```swift
import Foundation

public struct SeededRandomNumberGenerator: RandomNumberGenerator, Sendable {
    private var state: UInt64

    public init(seed: UInt64) {
        self.state = seed == 0 ? 0xdeadbeef : seed
    }

    public mutating func next() -> UInt64 {
        state = 2862933555777941757 &* state &+ 3037000493
        return state
    }
}

public struct ContactPicker: Sendable {
    private var random: SeededRandomNumberGenerator
    private let recentCopyCooldown: TimeInterval

    public init(
        random: SeededRandomNumberGenerator = SeededRandomNumberGenerator(seed: UInt64(Date().timeIntervalSince1970)),
        recentCopyCooldown: TimeInterval = 60 * 60 * 24 * 3
    ) {
        self.random = random
        self.recentCopyCooldown = recentCopyCooldown
    }

    public func pickContacts(
        from contacts: [Contact],
        logs: [InteractionLog],
        now: Date,
        countRange: ClosedRange<Int> = 2...5
    ) -> [Contact] {
        var mutableRandom = random
        let enabled = contacts.filter(\.isEnabled)
        guard !enabled.isEmpty else { return [] }

        let targetCount = min(
            enabled.count,
            Int.random(in: countRange, using: &mutableRandom)
        )

        let copiedThisMonth = Set(logs.filter { log in
            log.action.countsAsOutreach && Calendar.current.isDate(log.timestamp, equalTo: now, toGranularity: .month)
        }.map(\.contactID))

        let recentCopied = Set(logs.filter { log in
            log.action.countsAsOutreach && now.timeIntervalSince(log.timestamp) < recentCopyCooldown
        }.map(\.contactID))

        var selected: [Contact] = []
        var remaining = enabled

        let coveragePool = remaining.filter { !copiedThisMonth.contains($0.id) }
        for contact in weightedSample(from: coveragePool, count: min(targetCount, coveragePool.count), recentCopied: recentCopied, random: &mutableRandom) {
            selected.append(contact)
            remaining.removeAll { $0.id == contact.id }
        }

        if selected.count < targetCount {
            let more = weightedSample(
                from: remaining,
                count: targetCount - selected.count,
                recentCopied: recentCopied,
                random: &mutableRandom
            )
            selected.append(contentsOf: more)
        }

        return selected
    }

    private func weightedSample(
        from contacts: [Contact],
        count: Int,
        recentCopied: Set<UUID>,
        random: inout SeededRandomNumberGenerator
    ) -> [Contact] {
        var pool = contacts
        var result: [Contact] = []

        while !pool.isEmpty && result.count < count {
            let weighted = pool.map { contact in
                let cooldownPenalty = recentCopied.contains(contact.id) ? 0 : contact.weight
                return (contact, max(cooldownPenalty, pool.count == 1 ? 1 : 0))
            }
            let total = weighted.reduce(0) { $0 + $1.1 }
            guard total > 0 else { break }

            var ticket = Int.random(in: 0..<total, using: &random)
            var picked = weighted[0].0
            for item in weighted {
                ticket -= item.1
                if ticket < 0 {
                    picked = item.0
                    break
                }
            }

            result.append(picked)
            pool.removeAll { $0.id == picked.id }
        }

        return result
    }
}
```

- [ ] **Step 4: Run tests**

Run:

```bash
swift test --filter ContactPickerTests
```

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add Sources/QuickGreetCore/Selection Tests/QuickGreetCoreTests/ContactPickerTests.swift
git commit -m "feat: add coverage-aware contact picker"
```

---

### Task 4: Implement Sensitive Topic Filtering and Content Ranking

**Files:**
- Create: `Sources/QuickGreetCore/Content/SensitiveTopicFilter.swift`
- Create: `Sources/QuickGreetCore/Content/ContentRanker.swift`
- Create: `Tests/QuickGreetCoreTests/SensitiveTopicFilterTests.swift`

- [ ] **Step 1: Add failing tests**

Create `Tests/QuickGreetCoreTests/SensitiveTopicFilterTests.swift`:

```swift
import XCTest
@testable import QuickGreetCore

final class SensitiveTopicFilterTests: XCTestCase {
    func testFilterRejectsHeavyOrRiskyTopics() {
        let filter = SensitiveTopicFilter()

        XCTAssertFalse(filter.isAllowed(title: "重大灾难造成多人伤亡", summary: "救援仍在继续"))
        XCTAssertFalse(filter.isAllowed(title: "某国战争冲突升级", summary: "局势紧张"))
        XCTAssertFalse(filter.isAllowed(title: "明日必涨股票推荐", summary: "投资建议"))
        XCTAssertFalse(filter.isAllowed(title: "这种疾病非常可怕", summary: "恐吓式健康内容"))
    }

    func testFilterAllowsUsefulTechnologyAndHealthTopics() {
        let filter = SensitiveTopicFilter()

        XCTAssertTrue(filter.isAllowed(title: "AI 辅助医生整理病历", summary: "减少重复录入时间"))
        XCTAssertTrue(filter.isAllowed(title: "新型可穿戴设备关注睡眠质量", summary: "偏生活方式的健康科技"))
    }

    func testRankerPrefersMatchingTagsAndRecentNews() {
        let now = Date(timeIntervalSince1970: 1_777_800_000)
        let items = [
            item(title: "普通科技资讯", topic: .technology, fetchedAt: now.addingTimeInterval(-1000)),
            item(title: "AI 医疗工具更新", topic: .medicalHealth, fetchedAt: now)
        ]
        let ranker = ContentRanker()

        let ranked = ranker.rank(items, forTags: ["AI", "医疗健康"], now: now)

        XCTAssertEqual(ranked.first?.title, "AI 医疗工具更新")
    }

    private func item(title: String, topic: NewsTopic, fetchedAt: Date) -> ContentItem {
        ContentItem(
            title: title,
            summary: title,
            sourceName: "Test",
            sourceURL: URL(string: "https://example.com"),
            topic: topic,
            sourceType: .news,
            publishedAt: fetchedAt,
            fetchedAt: fetchedAt,
            expiresAt: fetchedAt.addingTimeInterval(60 * 60 * 24)
        )
    }
}
```

- [ ] **Step 2: Run tests to verify failure**

Run:

```bash
swift test --filter SensitiveTopicFilterTests
```

Expected: FAIL because `SensitiveTopicFilter` and `ContentRanker` do not exist.

- [ ] **Step 3: Implement sensitive topic filter**

Create `Sources/QuickGreetCore/Content/SensitiveTopicFilter.swift`:

```swift
import Foundation

public struct SensitiveTopicFilter: Sendable {
    private let blockedTerms: [String]

    public init(blockedTerms: [String] = [
        "灾难", "伤亡", "死亡", "战争", "冲突", "袭击", "政治",
        "选举", "暴力", "恐怖", "必涨", "投资建议", "稳赚",
        "可怕", "绝症", "癌症晚期"
    ]) {
        self.blockedTerms = blockedTerms
    }

    public func isAllowed(title: String, summary: String) -> Bool {
        let text = "\(title) \(summary)".lowercased()
        return !blockedTerms.contains { text.contains($0.lowercased()) }
    }

    public func filter(_ items: [ContentItem]) -> [ContentItem] {
        items.filter { isAllowed(title: $0.title, summary: $0.summary) }
    }
}
```

- [ ] **Step 4: Implement content ranker**

Create `Sources/QuickGreetCore/Content/ContentRanker.swift`:

```swift
import Foundation

public struct ContentRanker: Sendable {
    public init() {}

    public func rank(_ items: [ContentItem], forTags tags: [String], now: Date) -> [ContentItem] {
        items.sorted { lhs, rhs in
            score(lhs, tags: tags, now: now) > score(rhs, tags: tags, now: now)
        }
    }

    private func score(_ item: ContentItem, tags: [String], now: Date) -> Double {
        let text = "\(item.title) \(item.summary)".lowercased()
        let tagScore = tags.reduce(0.0) { partial, tag in
            partial + (text.contains(tag.lowercased()) ? 5.0 : 0.0)
        }
        let topicScore: Double = switch item.topic {
        case .ai: 4
        case .technology: 3
        case .medicalHealth: 4
        case .generalFallback: 1
        }
        let age = now.timeIntervalSince(item.publishedAt ?? item.fetchedAt)
        let freshness = max(0, 3 - age / (60 * 60 * 24))
        return tagScore + topicScore + freshness
    }
}
```

- [ ] **Step 5: Run tests and commit**

```bash
swift test --filter SensitiveTopicFilterTests
swift test
git add Sources/QuickGreetCore/Content Tests/QuickGreetCoreTests/SensitiveTopicFilterTests.swift
git commit -m "feat: add content filtering and ranking"
```

Expected: all tests pass.

---

### Task 5: Implement Local Greeting Engine and Anonymized Prompt Builder

**Files:**
- Create: `Sources/QuickGreetCore/Greeting/GreetingEngine.swift`
- Create: `Sources/QuickGreetCore/Greeting/LocalTemplateEngine.swift`
- Create: `Sources/QuickGreetCore/Greeting/PromptBuilder.swift`
- Create: `Tests/QuickGreetCoreTests/GreetingEngineTests.swift`
- Create: `Tests/QuickGreetCoreTests/PromptBuilderTests.swift`

- [ ] **Step 1: Add greeting tests**

Create `Tests/QuickGreetCoreTests/GreetingEngineTests.swift`:

```swift
import XCTest
@testable import QuickGreetCore

final class GreetingEngineTests: XCTestCase {
    func testLocalTemplateSoundsLikeSharingNews() {
        let contact = Contact(fullName: "张三", surname: "张", category: "朋友", tags: ["AI"], weight: 5)
        let content = ContentItem(
            title: "AI 工具开始帮助医生整理病历",
            summary: "减少重复录入时间",
            sourceName: "Example",
            sourceURL: URL(string: "https://example.com/ai-health"),
            topic: .medicalHealth,
            sourceType: .news,
            publishedAt: Date(),
            fetchedAt: Date(),
            expiresAt: Date().addingTimeInterval(86400)
        )
        let engine = LocalTemplateEngine()

        let greeting = engine.generate(contact: contact, content: content)

        XCTAssertTrue(greeting.text.contains("张"))
        XCTAssertTrue(greeting.text.contains("看到"))
        XCTAssertTrue(greeting.text.contains("AI"))
        XCTAssertFalse(greeting.text.contains("万事如意"))
        XCTAssertEqual(greeting.link, URL(string: "https://example.com/ai-health"))
    }

    func testGenericFallbackIsCopyableWithoutContent() {
        let contact = Contact(fullName: "李四", surname: "李", category: "客户", tags: [], weight: 4)
        let engine = LocalTemplateEngine()

        let greeting = engine.generate(contact: contact, content: nil)

        XCTAssertTrue(greeting.text.contains("李"))
        XCTAssertFalse(greeting.text.isEmpty)
        XCTAssertNil(greeting.link)
    }
}
```

- [ ] **Step 2: Add prompt privacy tests**

Create `Tests/QuickGreetCoreTests/PromptBuilderTests.swift`:

```swift
import XCTest
@testable import QuickGreetCore

final class PromptBuilderTests: XCTestCase {
    func testPromptDoesNotContainFullNameOrNotes() {
        let contact = Contact(
            fullName: "王小红",
            surname: "王",
            category: "客户",
            tags: ["医疗健康"],
            weight: 7,
            notes: "只存在本地的隐私备注"
        )
        let builder = PromptBuilder()

        let prompt = builder.buildPrompt(
            contact: contact.anonymizedContext,
            contentTitle: "AI 医疗新闻",
            contentSummary: "一个轻量新闻摘要"
        )

        XCTAssertTrue(prompt.contains("王"))
        XCTAssertTrue(prompt.contains("客户"))
        XCTAssertTrue(prompt.contains("医疗健康"))
        XCTAssertFalse(prompt.contains("王小红"))
        XCTAssertFalse(prompt.contains("隐私备注"))
    }
}
```

- [ ] **Step 3: Run tests to verify failure**

Run:

```bash
swift test --filter GreetingEngineTests
swift test --filter PromptBuilderTests
```

Expected: FAIL because greeting types do not exist.

- [ ] **Step 4: Implement greeting types and local engine**

Create `Sources/QuickGreetCore/Greeting/GreetingEngine.swift`:

```swift
import Foundation

public struct Greeting: Equatable, Sendable {
    public var text: String
    public var link: URL?
    public var sourceType: ContentSourceType

    public init(text: String, link: URL?, sourceType: ContentSourceType) {
        self.text = text
        self.link = link
        self.sourceType = sourceType
    }

    public var textWithLink: String {
        guard let link else { return text }
        return "\(text)\n\(link.absoluteString)"
    }
}

public protocol GreetingGenerating: Sendable {
    func generate(contact: Contact, content: ContentItem?) -> Greeting
}
```

Create `Sources/QuickGreetCore/Greeting/LocalTemplateEngine.swift`:

```swift
import Foundation

public struct LocalTemplateEngine: GreetingGenerating {
    public init() {}

    public func generate(contact: Contact, content: ContentItem?) -> Greeting {
        guard let content else {
            return Greeting(
                text: "\(contact.surname)好，刚刚想到你，最近有空可以聊聊近况。",
                link: nil,
                sourceType: .genericFallback
            )
        }

        let topic = contact.tags.first ?? readableTopic(content.topic)
        let text = "\(contact.surname)好，看到一条\(topic)相关的消息：\(content.title)。感觉可能和你关注的方向有点关系，顺手发你看看。"
        return Greeting(text: text, link: content.sourceURL, sourceType: content.sourceType)
    }

    private func readableTopic(_ topic: NewsTopic) -> String {
        switch topic {
        case .ai: "AI"
        case .technology: "科技"
        case .medicalHealth: "医疗健康"
        case .generalFallback: "今天"
        }
    }
}
```

- [ ] **Step 5: Implement prompt builder**

Create `Sources/QuickGreetCore/Greeting/PromptBuilder.swift`:

```swift
import Foundation

public struct PromptBuilder: Sendable {
    public init() {}

    public func buildPrompt(
        contact: AnonymizedContactContext,
        contentTitle: String,
        contentSummary: String
    ) -> String {
        """
        你是 QuickGreet 的问候语生成器。请写一条微信聊天场景里的自然短消息。

        原则：
        - 像分享一条消息，不像正式祝福
        - 不油腻，不夸张，不使用万事如意这类套话
        - 输出语言：\(contact.languageCode)
        - 可称呼对方为：\(contact.surname)
        - 关系分类：\(contact.category)
        - 对方标签：\(contact.tags.joined(separator: "、"))

        可参考消息：
        标题：\(contentTitle)
        摘要：\(contentSummary)

        只输出最终可复制的聊天内容。
        """
    }
}
```

- [ ] **Step 6: Run tests and commit**

```bash
swift test --filter GreetingEngineTests
swift test --filter PromptBuilderTests
swift test
git add Sources/QuickGreetCore/Greeting Tests/QuickGreetCoreTests/GreetingEngineTests.swift Tests/QuickGreetCoreTests/PromptBuilderTests.swift
git commit -m "feat: add local greeting generation"
```

Expected: all tests pass.

---

### Task 6: Implement CSV Import and Export With Pro Gate

**Files:**
- Create: `Sources/QuickGreetCore/CSV/ContactCSVCodec.swift`
- Create: `Sources/QuickGreetCore/Licensing/LicenseGate.swift`
- Create: `Tests/QuickGreetCoreTests/ContactCSVCodecTests.swift`
- Create: `Tests/QuickGreetCoreTests/LicenseGateTests.swift`

- [ ] **Step 1: Add tests**

Create `Tests/QuickGreetCoreTests/ContactCSVCodecTests.swift`:

```swift
import XCTest
@testable import QuickGreetCore

final class ContactCSVCodecTests: XCTestCase {
    func testDecodeContactsFromCSV() throws {
        let csv = """
        name,category,tags,weight,language,notes,enabled
        张三,朋友,"AI;跑步;上海",5,zh-Hans,"大学同学",true
        """
        let codec = ContactCSVCodec()

        let contacts = try codec.decode(csv)

        XCTAssertEqual(contacts.count, 1)
        XCTAssertEqual(contacts[0].fullName, "张三")
        XCTAssertEqual(contacts[0].surname, "张")
        XCTAssertEqual(contacts[0].tags, ["AI", "跑步", "上海"])
        XCTAssertEqual(contacts[0].weight, 5)
        XCTAssertTrue(contacts[0].isEnabled)
    }

    func testEncodeContactsToCSV() throws {
        let contact = Contact(fullName: "李四", surname: "李", category: "客户", tags: ["科技"], weight: 8, notes: "备注")
        let codec = ContactCSVCodec()

        let csv = try codec.encode([contact])

        XCTAssertTrue(csv.contains("name,category,tags,weight,language,notes,enabled"))
        XCTAssertTrue(csv.contains("李四,客户,科技,8,zh-Hans,备注,true"))
    }
}
```

Create `Tests/QuickGreetCoreTests/LicenseGateTests.swift`:

```swift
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
}
```

- [ ] **Step 2: Run tests to verify failure**

Run:

```bash
swift test --filter ContactCSVCodecTests
swift test --filter LicenseGateTests
```

Expected: FAIL because CSV and license gate types do not exist.

- [ ] **Step 3: Implement CSV codec**

Create `Sources/QuickGreetCore/CSV/ContactCSVCodec.swift`:

```swift
import Foundation

public enum ContactCSVError: Error, Equatable {
    case missingHeader
    case invalidColumnCount(line: Int)
}

public struct ContactCSVCodec: Sendable {
    public init() {}

    public func decode(_ csv: String) throws -> [Contact] {
        let rows = csv.split(whereSeparator: \.isNewline).map(String.init)
        guard rows.first == "name,category,tags,weight,language,notes,enabled" else {
            throw ContactCSVError.missingHeader
        }

        return try rows.dropFirst().enumerated().map { offset, row in
            let columns = parseRow(row)
            guard columns.count == 7 else {
                throw ContactCSVError.invalidColumnCount(line: offset + 2)
            }

            return Contact(
                fullName: columns[0],
                surname: String(columns[0].prefix(1)),
                category: columns[1],
                tags: columns[2].split(separator: ";").map(String.init),
                weight: Int(columns[3]) ?? 1,
                languageCode: columns[4],
                notes: columns[5],
                isEnabled: columns[6].lowercased() == "true"
            )
        }
    }

    public func encode(_ contacts: [Contact]) throws -> String {
        let header = "name,category,tags,weight,language,notes,enabled"
        let rows = contacts.map { contact in
            [
                escape(contact.fullName),
                escape(contact.category),
                escape(contact.tags.joined(separator: ";")),
                String(contact.weight),
                escape(contact.languageCode),
                escape(contact.notes),
                String(contact.isEnabled)
            ].joined(separator: ",")
        }
        return ([header] + rows).joined(separator: "\n")
    }

    private func parseRow(_ row: String) -> [String] {
        var values: [String] = []
        var current = ""
        var inQuotes = false
        var iterator = row.makeIterator()

        while let char = iterator.next() {
            if char == "\"" {
                inQuotes.toggle()
            } else if char == "," && !inQuotes {
                values.append(current)
                current = ""
            } else {
                current.append(char)
            }
        }

        values.append(current)
        return values
    }

    private func escape(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") || value.contains(";") {
            return "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\""
        }
        return value
    }
}
```

- [ ] **Step 4: Implement license gate**

Create `Sources/QuickGreetCore/Licensing/LicenseGate.swift`:

```swift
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
```

- [ ] **Step 5: Run tests and commit**

```bash
swift test --filter ContactCSVCodecTests
swift test --filter LicenseGateTests
swift test
git add Sources/QuickGreetCore/CSV Sources/QuickGreetCore/Licensing Tests/QuickGreetCoreTests/ContactCSVCodecTests.swift Tests/QuickGreetCoreTests/LicenseGateTests.swift
git commit -m "feat: add CSV codec and license gates"
```

Expected: all tests pass.

---

### Task 7: Implement RSS Parsing and Content Pipeline

**Files:**
- Create: `Sources/QuickGreetCore/Content/RSSFeedParser.swift`
- Create: `Sources/QuickGreetCore/Content/ContentPipeline.swift`
- Create: `Tests/QuickGreetCoreTests/RSSFeedParserTests.swift`

- [ ] **Step 1: Add RSS parser tests**

Create `Tests/QuickGreetCoreTests/RSSFeedParserTests.swift`:

```swift
import XCTest
@testable import QuickGreetCore

final class RSSFeedParserTests: XCTestCase {
    func testParserExtractsRSSItems() throws {
        let xml = """
        <rss><channel>
          <title>Example Feed</title>
          <item>
            <title>AI 医疗工具更新</title>
            <description>帮助医生减少重复录入</description>
            <link>https://example.com/story</link>
            <pubDate>Fri, 15 May 2026 08:00:00 GMT</pubDate>
          </item>
        </channel></rss>
        """
        let parser = RSSFeedParser()

        let items = try parser.parse(
            Data(xml.utf8),
            sourceName: "Example Feed",
            topic: .medicalHealth,
            fetchedAt: Date(timeIntervalSince1970: 1_777_800_000)
        )

        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items[0].title, "AI 医疗工具更新")
        XCTAssertEqual(items[0].sourceURL, URL(string: "https://example.com/story"))
        XCTAssertEqual(items[0].sourceType, .news)
    }

    func testPipelineFiltersAndRanksItems() {
        let now = Date(timeIntervalSince1970: 1_777_800_000)
        let allowed = ContentItem(title: "AI 医疗工具更新", summary: "有用", sourceName: "A", sourceURL: nil, topic: .medicalHealth, sourceType: .news, publishedAt: now, fetchedAt: now, expiresAt: now.addingTimeInterval(86400))
        let blocked = ContentItem(title: "战争冲突升级", summary: "沉重", sourceName: "B", sourceURL: nil, topic: .generalFallback, sourceType: .news, publishedAt: now, fetchedAt: now, expiresAt: now.addingTimeInterval(86400))
        let pipeline = ContentPipeline(filter: SensitiveTopicFilter(), ranker: ContentRanker())

        let result = pipeline.prepare([blocked, allowed], tags: ["AI"], now: now)

        XCTAssertEqual(result.map(\.title), ["AI 医疗工具更新"])
    }
}
```

- [ ] **Step 2: Run tests to verify failure**

Run:

```bash
swift test --filter RSSFeedParserTests
```

Expected: FAIL because parser and pipeline do not exist.

- [ ] **Step 3: Implement RSS parser**

Create `Sources/QuickGreetCore/Content/RSSFeedParser.swift`:

```swift
import Foundation

public enum RSSFeedParserError: Error {
    case invalidEncoding
}

public struct RSSFeedParser: Sendable {
    public init() {}

    public func parse(
        _ data: Data,
        sourceName: String,
        topic: NewsTopic,
        fetchedAt: Date
    ) throws -> [ContentItem] {
        guard let xml = String(data: data, encoding: .utf8) else {
            throw RSSFeedParserError.invalidEncoding
        }

        return blocks(named: "item", in: xml).compactMap { block in
            guard let title = value(named: "title", in: block), !title.isEmpty else { return nil }
            let description = value(named: "description", in: block) ?? ""
            let link = value(named: "link", in: block).flatMap(URL.init(string:))
            let published = value(named: "pubDate", in: block).flatMap(Self.rfc822.date(from:))
            return ContentItem(
                title: decodeEntities(title),
                summary: decodeEntities(description),
                sourceName: sourceName,
                sourceURL: link,
                topic: topic,
                sourceType: .news,
                publishedAt: published,
                fetchedAt: fetchedAt,
                expiresAt: Calendar.current.date(byAdding: .day, value: 1, to: fetchedAt) ?? fetchedAt.addingTimeInterval(86400)
            )
        }
    }

    private func blocks(named name: String, in xml: String) -> [String] {
        let pattern = "<\(name)[^>]*>(.*?)</\(name)>"
        return matches(pattern: pattern, in: xml)
    }

    private func value(named name: String, in xml: String) -> String? {
        let pattern = "<\(name)[^>]*>(.*?)</\(name)>"
        return matches(pattern: pattern, in: xml).first?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func matches(pattern: String, in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators, .caseInsensitive]) else {
            return []
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, range: range).compactMap { match in
            guard let range = Range(match.range(at: 1), in: text) else { return nil }
            return String(text[range])
        }
    }

    private func decodeEntities(_ value: String) -> String {
        value
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
    }

    private static let rfc822: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return formatter
    }()
}
```

- [ ] **Step 4: Implement content pipeline**

Create `Sources/QuickGreetCore/Content/ContentPipeline.swift`:

```swift
import Foundation

public struct ContentPipeline: Sendable {
    private let filter: SensitiveTopicFilter
    private let ranker: ContentRanker

    public init(filter: SensitiveTopicFilter, ranker: ContentRanker) {
        self.filter = filter
        self.ranker = ranker
    }

    public func prepare(_ items: [ContentItem], tags: [String], now: Date) -> [ContentItem] {
        let liveItems = items.filter { $0.expiresAt > now }
        let safeItems = filter.filter(liveItems)
        return ranker.rank(safeItems, forTags: tags, now: now)
    }
}
```

- [ ] **Step 5: Run tests and commit**

```bash
swift test --filter RSSFeedParserTests
swift test
git add Sources/QuickGreetCore/Content Tests/QuickGreetCoreTests/RSSFeedParserTests.swift
git commit -m "feat: add RSS content pipeline"
```

Expected: all tests pass.

---

### Task 8: Add Keychain API Key Store

**Files:**
- Create: `Sources/QuickGreetCore/Secrets/APIKeyStore.swift`

- [ ] **Step 1: Add the API key store protocol and Keychain implementation**

Create `Sources/QuickGreetCore/Secrets/APIKeyStore.swift`:

```swift
import Foundation
import Security

public protocol APIKeyStoring: Sendable {
    func readAPIKey() throws -> String?
    func saveAPIKey(_ key: String) throws
    func deleteAPIKey() throws
}

public enum APIKeyStoreError: Error {
    case keychainStatus(OSStatus)
}

public final class KeychainAPIKeyStore: APIKeyStoring, @unchecked Sendable {
    private let service: String
    private let account: String

    public init(service: String = "com.quickgreet.app", account: String = "model-api-key") {
        self.service = service
        self.account = account
    }

    public func readAPIKey() throws -> String? {
        var query = baseQuery()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw APIKeyStoreError.keychainStatus(status) }
        guard let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    public func saveAPIKey(_ key: String) throws {
        try deleteAPIKey()
        var query = baseQuery()
        query[kSecValueData as String] = Data(key.utf8)
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else { throw APIKeyStoreError.keychainStatus(status) }
    }

    public func deleteAPIKey() throws {
        let status = SecItemDelete(baseQuery() as CFDictionary)
        if status == errSecItemNotFound { return }
        guard status == errSecSuccess else { throw APIKeyStoreError.keychainStatus(status) }
    }

    private func baseQuery() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }
}
```

- [ ] **Step 2: Build all targets**

Run:

```bash
swift build
swift test
```

Expected: build and tests pass.

- [ ] **Step 3: Commit**

```bash
git add Sources/QuickGreetCore/Secrets/APIKeyStore.swift
git commit -m "feat: add keychain API key storage"
```

---

### Task 9: Implement SwiftData Persistence

**Files:**
- Create: `Sources/QuickGreetCore/Persistence/DataStore.swift`
- Create: `Sources/QuickGreetCore/Persistence/SwiftDataModels.swift`
- Create: `Sources/QuickGreetCore/Persistence/SwiftDataStore.swift`
- Create: `Tests/QuickGreetCoreTests/SwiftDataStoreTests.swift`

- [ ] **Step 1: Add persistence tests**

Create `Tests/QuickGreetCoreTests/SwiftDataStoreTests.swift`:

```swift
import XCTest
import SwiftData
@testable import QuickGreetCore

final class SwiftDataStoreTests: XCTestCase {
    func testStoreSavesAndFetchesContacts() throws {
        let store = try SwiftDataStore.inMemory()
        let contact = Contact(fullName: "张三", surname: "张", category: "朋友", tags: ["AI"], weight: 6)

        try store.saveContact(contact)
        let contacts = try store.fetchContacts()

        XCTAssertEqual(contacts.count, 1)
        XCTAssertEqual(contacts[0].fullName, "张三")
        XCTAssertEqual(contacts[0].tags, ["AI"])
    }

    func testStoreLogsCopyInteractionWithoutGreetingText() throws {
        let store = try SwiftDataStore.inMemory()
        let contact = Contact(fullName: "李四", surname: "李", category: "客户", tags: [], weight: 8)
        try store.saveContact(contact)

        try store.saveInteraction(
            InteractionLog(contactID: contact.id, action: .copyGreeting, includedLink: false, contentSourceType: .news)
        )

        let logs = try store.fetchInteractionLogs()
        XCTAssertEqual(logs.count, 1)
        XCTAssertEqual(logs[0].action, .copyGreeting)
    }
}
```

- [ ] **Step 2: Run tests to verify failure**

Run:

```bash
swift test --filter SwiftDataStoreTests
```

Expected: FAIL because persistence types do not exist.

- [ ] **Step 3: Define data store protocol**

Create `Sources/QuickGreetCore/Persistence/DataStore.swift`:

```swift
import Foundation

public protocol DataStore: Sendable {
    func fetchContacts() throws -> [Contact]
    func saveContact(_ contact: Contact) throws
    func deleteContact(id: UUID) throws
    func fetchInteractionLogs() throws -> [InteractionLog]
    func saveInteraction(_ log: InteractionLog) throws
    func fetchContentCache() throws -> [ContentItem]
    func replaceContentCache(_ items: [ContentItem]) throws
    func clearDailyCache() throws
    func fetchNewsSources() throws -> [NewsSource]
    func saveNewsSource(_ source: NewsSource) throws
}
```

- [ ] **Step 4: Add SwiftData model classes**

Create `Sources/QuickGreetCore/Persistence/SwiftDataModels.swift`:

```swift
import Foundation
import SwiftData

@Model
public final class StoredContact {
    @Attribute(.unique) public var id: UUID
    public var fullName: String
    public var surname: String
    public var category: String
    public var tags: [String]
    public var weight: Int
    public var languageCode: String
    public var notes: String
    public var isEnabled: Bool
    public var createdAt: Date
    public var updatedAt: Date

    public init(contact: Contact) {
        self.id = contact.id
        self.fullName = contact.fullName
        self.surname = contact.surname
        self.category = contact.category
        self.tags = contact.tags
        self.weight = contact.weight
        self.languageCode = contact.languageCode
        self.notes = contact.notes
        self.isEnabled = contact.isEnabled
        self.createdAt = contact.createdAt
        self.updatedAt = contact.updatedAt
    }

    public var contact: Contact {
        Contact(id: id, fullName: fullName, surname: surname, category: category, tags: tags, weight: weight, languageCode: languageCode, notes: notes, isEnabled: isEnabled, createdAt: createdAt, updatedAt: updatedAt)
    }
}

@Model
public final class StoredInteractionLog {
    @Attribute(.unique) public var id: UUID
    public var contactID: UUID
    public var actionRawValue: String
    public var timestamp: Date
    public var includedLink: Bool
    public var contentSourceTypeRawValue: String

    public init(log: InteractionLog) {
        self.id = log.id
        self.contactID = log.contactID
        self.actionRawValue = log.action.rawValue
        self.timestamp = log.timestamp
        self.includedLink = log.includedLink
        self.contentSourceTypeRawValue = log.contentSourceType.rawValue
    }

    public var log: InteractionLog {
        InteractionLog(
            id: id,
            contactID: contactID,
            action: InteractionAction(rawValue: actionRawValue) ?? .shown,
            timestamp: timestamp,
            includedLink: includedLink,
            contentSourceType: ContentSourceType(rawValue: contentSourceTypeRawValue) ?? .genericFallback
        )
    }
}

@Model
public final class StoredNewsSource {
    @Attribute(.unique) public var id: UUID
    public var name: String
    public var urlString: String
    public var topicRawValue: String
    public var isEnabled: Bool
    public var createdAt: Date
    public var updatedAt: Date

    public init(source: NewsSource) {
        self.id = source.id
        self.name = source.name
        self.urlString = source.url.absoluteString
        self.topicRawValue = source.topic.rawValue
        self.isEnabled = source.isEnabled
        self.createdAt = source.createdAt
        self.updatedAt = source.updatedAt
    }

    public var source: NewsSource? {
        guard let url = URL(string: urlString) else { return nil }
        return NewsSource(id: id, name: name, url: url, topic: NewsTopic(rawValue: topicRawValue) ?? .generalFallback, isEnabled: isEnabled, createdAt: createdAt, updatedAt: updatedAt)
    }
}

@Model
public final class StoredContentItem {
    @Attribute(.unique) public var id: UUID
    public var title: String
    public var summary: String
    public var sourceName: String
    public var sourceURLString: String?
    public var topicRawValue: String
    public var sourceTypeRawValue: String
    public var publishedAt: Date?
    public var fetchedAt: Date
    public var expiresAt: Date

    public init(item: ContentItem) {
        self.id = item.id
        self.title = item.title
        self.summary = item.summary
        self.sourceName = item.sourceName
        self.sourceURLString = item.sourceURL?.absoluteString
        self.topicRawValue = item.topic.rawValue
        self.sourceTypeRawValue = item.sourceType.rawValue
        self.publishedAt = item.publishedAt
        self.fetchedAt = item.fetchedAt
        self.expiresAt = item.expiresAt
    }

    public var item: ContentItem {
        ContentItem(id: id, title: title, summary: summary, sourceName: sourceName, sourceURL: sourceURLString.flatMap(URL.init(string:)), topic: NewsTopic(rawValue: topicRawValue) ?? .generalFallback, sourceType: ContentSourceType(rawValue: sourceTypeRawValue) ?? .genericFallback, publishedAt: publishedAt, fetchedAt: fetchedAt, expiresAt: expiresAt)
    }
}
```

- [ ] **Step 5: Implement SwiftData store**

Create `Sources/QuickGreetCore/Persistence/SwiftDataStore.swift`:

```swift
import Foundation
import SwiftData

public final class SwiftDataStore: DataStore, @unchecked Sendable {
    private let container: ModelContainer

    public init(container: ModelContainer) {
        self.container = container
    }

    public static func persistent() throws -> SwiftDataStore {
        let schema = Schema([StoredContact.self, StoredInteractionLog.self, StoredNewsSource.self, StoredContentItem.self])
        let container = try ModelContainer(for: schema)
        return SwiftDataStore(container: container)
    }

    public static func inMemory() throws -> SwiftDataStore {
        let schema = Schema([StoredContact.self, StoredInteractionLog.self, StoredNewsSource.self, StoredContentItem.self])
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        return SwiftDataStore(container: container)
    }

    public func fetchContacts() throws -> [Contact] {
        try context().fetch(FetchDescriptor<StoredContact>()).map(\.contact)
    }

    public func saveContact(_ contact: Contact) throws {
        let ctx = context()
        let id = contact.id
        let descriptor = FetchDescriptor<StoredContact>(predicate: #Predicate { $0.id == id })
        if let existing = try ctx.fetch(descriptor).first {
            existing.fullName = contact.fullName
            existing.surname = contact.surname
            existing.category = contact.category
            existing.tags = contact.tags
            existing.weight = contact.weight
            existing.languageCode = contact.languageCode
            existing.notes = contact.notes
            existing.isEnabled = contact.isEnabled
            existing.updatedAt = contact.updatedAt
        } else {
            ctx.insert(StoredContact(contact: contact))
        }
        try ctx.save()
    }

    public func deleteContact(id: UUID) throws {
        let ctx = context()
        let descriptor = FetchDescriptor<StoredContact>(predicate: #Predicate { $0.id == id })
        for item in try ctx.fetch(descriptor) {
            ctx.delete(item)
        }
        try ctx.save()
    }

    public func fetchInteractionLogs() throws -> [InteractionLog] {
        try context().fetch(FetchDescriptor<StoredInteractionLog>()).map(\.log)
    }

    public func saveInteraction(_ log: InteractionLog) throws {
        let ctx = context()
        ctx.insert(StoredInteractionLog(log: log))
        try ctx.save()
    }

    public func fetchContentCache() throws -> [ContentItem] {
        try context().fetch(FetchDescriptor<StoredContentItem>()).map(\.item)
    }

    public func replaceContentCache(_ items: [ContentItem]) throws {
        try clearDailyCache()
        let ctx = context()
        items.forEach { ctx.insert(StoredContentItem(item: $0)) }
        try ctx.save()
    }

    public func clearDailyCache() throws {
        let ctx = context()
        for item in try ctx.fetch(FetchDescriptor<StoredContentItem>()) {
            ctx.delete(item)
        }
        try ctx.save()
    }

    public func fetchNewsSources() throws -> [NewsSource] {
        try context().fetch(FetchDescriptor<StoredNewsSource>()).compactMap(\.source)
    }

    public func saveNewsSource(_ source: NewsSource) throws {
        let ctx = context()
        ctx.insert(StoredNewsSource(source: source))
        try ctx.save()
    }

    private func context() -> ModelContext {
        ModelContext(container)
    }
}
```

- [ ] **Step 6: Run tests and commit**

```bash
swift test --filter SwiftDataStoreTests
swift test
git add Sources/QuickGreetCore/Persistence Tests/QuickGreetCoreTests/SwiftDataStoreTests.swift
git commit -m "feat: add SwiftData persistence"
```

Expected: all tests pass on macOS 14+ SDK.

---

### Task 10: Build AppState Orchestration

**Files:**
- Create: `Sources/QuickGreetApp/App/AppState.swift`
- Create: `Sources/QuickGreetApp/App/Bootstrap.swift`
- Modify: `Sources/QuickGreetApp/QuickGreetApp.swift`

- [ ] **Step 1: Implement app bootstrap**

Create `Sources/QuickGreetApp/App/Bootstrap.swift`:

```swift
import Foundation
import QuickGreetCore

struct Bootstrap {
    static func makeAppState() -> AppState {
        let store = (try? SwiftDataStore.persistent()) ?? InMemoryFallbackStore()
        return AppState(
            store: store,
            picker: ContactPicker(),
            templateEngine: LocalTemplateEngine(),
            licenseGate: LicenseGate(),
            apiKeyStore: KeychainAPIKeyStore()
        )
    }
}

final class InMemoryFallbackStore: DataStore, @unchecked Sendable {
    private var contacts: [Contact] = [
        Contact(fullName: "张三", surname: "张", category: "朋友", tags: ["AI"], weight: 5),
        Contact(fullName: "李四", surname: "李", category: "客户", tags: ["科技"], weight: 8)
    ]
    private var logs: [InteractionLog] = []
    private var cache: [ContentItem] = []
    private var sources: [NewsSource] = []

    func fetchContacts() throws -> [Contact] { contacts }
    func saveContact(_ contact: Contact) throws {
        contacts.removeAll { $0.id == contact.id }
        contacts.append(contact)
    }
    func deleteContact(id: UUID) throws { contacts.removeAll { $0.id == id } }
    func fetchInteractionLogs() throws -> [InteractionLog] { logs }
    func saveInteraction(_ log: InteractionLog) throws { logs.append(log) }
    func fetchContentCache() throws -> [ContentItem] { cache }
    func replaceContentCache(_ items: [ContentItem]) throws { cache = items }
    func clearDailyCache() throws { cache = [] }
    func fetchNewsSources() throws -> [NewsSource] { sources }
    func saveNewsSource(_ source: NewsSource) throws { sources.append(source) }
}
```

- [ ] **Step 2: Implement AppState**

Create `Sources/QuickGreetApp/App/AppState.swift`:

```swift
import Foundation
import Observation
import AppKit
import QuickGreetCore

@MainActor
@Observable
final class AppState {
    struct Card: Identifiable {
        var id: UUID { contact.id }
        var contact: Contact
        var greeting: Greeting
    }

    private let store: DataStore
    private let picker: ContactPicker
    private let templateEngine: LocalTemplateEngine
    private let licenseGate: LicenseGate
    private let apiKeyStore: APIKeyStoring

    var cards: [Card] = []
    var contacts: [Contact] = []
    var license: LicenseState = .free
    var errorMessage: String?

    init(
        store: DataStore,
        picker: ContactPicker,
        templateEngine: LocalTemplateEngine,
        licenseGate: LicenseGate,
        apiKeyStore: APIKeyStoring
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
        max(0, contacts.filter(\.isEnabled).count - cards.count)
    }

    func reload() {
        do {
            contacts = try store.fetchContacts()
        } catch {
            errorMessage = "读取联系人失败"
        }
    }

    func refreshCards() {
        do {
            let logs = try store.fetchInteractionLogs()
            let picked = picker.pickContacts(from: contacts, logs: logs, now: Date())
            cards = picked.map { contact in
                Card(contact: contact, greeting: templateEngine.generate(contact: contact, content: try? store.fetchContentCache().first))
            }
            for contact in picked {
                try store.saveInteraction(InteractionLog(contactID: contact.id, action: .shown, includedLink: false, contentSourceType: cards.first { $0.contact.id == contact.id }?.greeting.sourceType ?? .genericFallback))
            }
        } catch {
            errorMessage = "生成推荐失败"
        }
    }

    func regenerate(cardID: UUID) {
        guard let index = cards.firstIndex(where: { $0.id == cardID }) else { return }
        cards[index].greeting = templateEngine.generate(contact: cards[index].contact, content: nil)
    }

    func copy(cardID: UUID, includeLink: Bool) {
        guard let card = cards.first(where: { $0.id == cardID }) else { return }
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
        } catch {
            errorMessage = "记录复制动作失败"
        }
    }

    func saveContact(_ contact: Contact) {
        do {
            var next = contacts.filter { $0.id != contact.id }
            next.append(contact)
            guard licenseGate.canEnableContacts(next, license: license) else {
                errorMessage = "免费版最多启用 10 个联系人"
                return
            }
            try store.saveContact(contact)
            reload()
            refreshCards()
        } catch {
            errorMessage = "保存联系人失败"
        }
    }
}
```

- [ ] **Step 3: Wire app state into app shell**

Modify `Sources/QuickGreetApp/QuickGreetApp.swift`:

```swift
import SwiftUI
import QuickGreetCore

@main
struct QuickGreetApp: App {
    @State private var appState = Bootstrap.makeAppState()

    var body: some Scene {
        MenuBarExtra("QuickGreet", systemImage: appState.badgeCount > 0 ? "sparkles" : "checkmark.circle") {
            MenuBarPopoverView(appState: appState)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(appState: appState)
        }
    }
}
```

- [ ] **Step 4: Build to verify missing views**

Run:

```bash
swift build
```

Expected: FAIL because `MenuBarPopoverView` and `SettingsView` do not exist.

- [ ] **Step 5: Commit after Task 11 adds views**

Do not commit this task alone if the build is failing. Continue directly to Task 11, then commit the app state and views together.

---

### Task 11: Build Menu Bar Popover and Settings UI

**Files:**
- Create: `Sources/QuickGreetApp/Views/MenuBarPopoverView.swift`
- Create: `Sources/QuickGreetApp/Views/ContactCardView.swift`
- Create: `Sources/QuickGreetApp/Views/SettingsView.swift`
- Create: `Sources/QuickGreetApp/Views/ContactEditorView.swift`
- Create: `Sources/QuickGreetApp/Views/NewsSourceEditorView.swift`

- [ ] **Step 1: Add menu bar popover view**

Create `Sources/QuickGreetApp/Views/MenuBarPopoverView.swift`:

```swift
import SwiftUI

struct MenuBarPopoverView: View {
    @Bindable var appState: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("QuickGreet")
                    .font(.headline)
                Spacer()
                Button {
                    appState.refreshCards()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help("换一批")
            }

            if appState.cards.isEmpty {
                ContentUnavailableView("暂无联系人", systemImage: "person.crop.circle.badge.plus", description: Text("在设置中添加联系人后开始推荐。"))
                    .frame(width: 340, height: 220)
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(appState.cards) { card in
                            ContactCardView(
                                card: card,
                                onCopy: { appState.copy(cardID: card.id, includeLink: false) },
                                onCopyWithLink: { appState.copy(cardID: card.id, includeLink: true) },
                                onRegenerate: { appState.regenerate(cardID: card.id) }
                            )
                        }
                    }
                }
                .frame(width: 360, maxHeight: 420)
            }

            if let error = appState.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
        .padding(12)
    }
}
```

- [ ] **Step 2: Add contact card view**

Create `Sources/QuickGreetApp/Views/ContactCardView.swift`:

```swift
import SwiftUI

struct ContactCardView: View {
    let card: AppState.Card
    let onCopy: () -> Void
    let onCopyWithLink: () -> Void
    let onRegenerate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(card.contact.fullName)
                    .font(.headline)
                Spacer()
                Text(card.contact.category)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if !card.contact.tags.isEmpty {
                Text(card.contact.tags.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text(card.greeting.text)
                .font(.callout)
                .lineLimit(4)
                .textSelection(.enabled)

            HStack {
                Button("复制话术", action: onCopy)
                Button("复制+链接", action: onCopyWithLink)
                Spacer()
                Button {
                    onRegenerate()
                } label: {
                    Image(systemName: "wand.and.stars")
                }
                .help("换一句")
            }
            .buttonStyle(.bordered)
        }
        .padding(10)
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.secondary.opacity(0.18), lineWidth: 1)
        )
    }
}
```

- [ ] **Step 3: Add settings view**

Create `Sources/QuickGreetApp/Views/SettingsView.swift`:

```swift
import SwiftUI
import QuickGreetCore

struct SettingsView: View {
    @Bindable var appState: AppState
    @State private var draft = Contact(fullName: "", surname: "", category: "朋友", tags: [], weight: 5)

    var body: some View {
        TabView {
            VStack(alignment: .leading, spacing: 12) {
                ContactEditorView(contact: $draft) {
                    let surname = draft.surname.isEmpty ? String(draft.fullName.prefix(1)) : draft.surname
                    appState.saveContact(Contact(fullName: draft.fullName, surname: surname, category: draft.category, tags: draft.tags, weight: draft.weight, languageCode: draft.languageCode, notes: draft.notes, isEnabled: draft.isEnabled))
                    draft = Contact(fullName: "", surname: "", category: "朋友", tags: [], weight: 5)
                }

                List(appState.contacts) { contact in
                    VStack(alignment: .leading) {
                        Text(contact.fullName)
                        Text("\(contact.category) · \(contact.tags.joined(separator: " · ")) · 权重 \(contact.weight)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding()
            .tabItem { Label("联系人", systemImage: "person.2") }

            NewsSourceEditorView()
                .padding()
                .tabItem { Label("新闻源", systemImage: "newspaper") }

            VStack(alignment: .leading, spacing: 12) {
                Text("免费版最多启用 10 个联系人。Pro 将解锁更多联系人、CSV 导入导出、批量编辑和统计。")
                Text("API Key 将保存到 macOS Keychain。")
                    .foregroundStyle(.secondary)
            }
            .padding()
            .tabItem { Label("设置", systemImage: "gear") }
        }
        .frame(width: 720, height: 520)
    }
}
```

- [ ] **Step 4: Add contact editor view**

Create `Sources/QuickGreetApp/Views/ContactEditorView.swift`:

```swift
import SwiftUI
import QuickGreetCore

struct ContactEditorView: View {
    @Binding var contact: Contact
    let onSave: () -> Void
    @State private var tagText = ""

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
            GridRow {
                Text("姓名")
                TextField("张三", text: $contact.fullName)
                Text("分类")
                TextField("朋友", text: $contact.category)
            }
            GridRow {
                Text("姓氏")
                TextField("张", text: $contact.surname)
                Text("语言")
                TextField("zh-Hans", text: $contact.languageCode)
            }
            GridRow {
                Text("标签")
                TextField("AI;跑步;上海", text: $tagText)
                    .onChange(of: tagText) { _, newValue in
                        contact.tags = newValue.split(separator: ";").map(String.init)
                    }
                Text("权重")
                Stepper(value: $contact.weight, in: 1...10) {
                    Text("\(contact.weight)")
                }
            }
            GridRow {
                Text("备注")
                TextField("只保存在本地", text: $contact.notes)
                Toggle("启用", isOn: $contact.isEnabled)
                Button("保存", action: onSave)
                    .disabled(contact.fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }
}
```

- [ ] **Step 5: Add news source editor stub**

Create `Sources/QuickGreetApp/Views/NewsSourceEditorView.swift`:

```swift
import SwiftUI

struct NewsSourceEditorView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("新闻源")
                .font(.headline)
            Text("第一版内置 AI、科技、医疗健康公开源，并允许在这里添加 RSS 地址。")
                .foregroundStyle(.secondary)
            TextField("https://example.com/feed.xml", text: .constant(""))
                .textFieldStyle(.roundedBorder)
            Button("添加新闻源") {}
                .disabled(true)
        }
    }
}
```

- [ ] **Step 6: Build app and commit Tasks 10-11 together**

Run:

```bash
swift build
swift test
```

Expected: build and tests pass.

Then commit:

```bash
git add Sources/QuickGreetApp
git commit -m "feat: add SwiftUI menu bar app shell"
```

---

### Task 12: Add Model Provider Protocol and Local Fallback Flow

**Files:**
- Create: `Sources/QuickGreetCore/Greeting/ModelGreetingProvider.swift`
- Modify: `Sources/QuickGreetApp/App/AppState.swift`

- [ ] **Step 1: Add model provider abstraction**

Create `Sources/QuickGreetCore/Greeting/ModelGreetingProvider.swift`:

```swift
import Foundation

public protocol ModelGreetingProviding: Sendable {
    func generateGreeting(prompt: String, apiKey: String) async throws -> String
}

public struct DisabledModelGreetingProvider: ModelGreetingProviding {
    public init() {}

    public func generateGreeting(prompt: String, apiKey: String) async throws -> String {
        throw ModelGreetingProviderError.disabled
    }
}

public enum ModelGreetingProviderError: Error {
    case disabled
    case emptyResponse
}
```

- [ ] **Step 2: Update AppState dependencies without changing behavior**

Modify `Sources/QuickGreetApp/App/AppState.swift` so the initializer accepts `modelProvider` and `promptBuilder`, while `refreshCards()` still uses local fallback when no key is present:

```swift
private let modelProvider: ModelGreetingProviding
private let promptBuilder: PromptBuilder
```

Use this initializer signature:

```swift
init(
    store: DataStore,
    picker: ContactPicker,
    templateEngine: LocalTemplateEngine,
    licenseGate: LicenseGate,
    apiKeyStore: APIKeyStoring,
    modelProvider: ModelGreetingProviding = DisabledModelGreetingProvider(),
    promptBuilder: PromptBuilder = PromptBuilder()
) {
    self.store = store
    self.picker = picker
    self.templateEngine = templateEngine
    self.licenseGate = licenseGate
    self.apiKeyStore = apiKeyStore
    self.modelProvider = modelProvider
    self.promptBuilder = promptBuilder
    reload()
    refreshCards()
}
```

- [ ] **Step 3: Build and test**

Run:

```bash
swift build
swift test
```

Expected: build and tests pass, app still uses local fallback.

- [ ] **Step 4: Commit**

```bash
git add Sources/QuickGreetCore/Greeting/ModelGreetingProvider.swift Sources/QuickGreetApp/App/AppState.swift
git commit -m "feat: add model greeting provider abstraction"
```

---

### Task 13: Wire Built-In News Sources and Cache Refresh

**Files:**
- Create: `Sources/QuickGreetCore/Content/BuiltInNewsSources.swift`
- Create: `Sources/QuickGreetCore/Content/FeedFetching.swift`
- Modify: `Sources/QuickGreetApp/App/AppState.swift`
- Modify: `Sources/QuickGreetApp/Views/NewsSourceEditorView.swift`

- [ ] **Step 1: Add built-in sources and fetcher protocol**

Create `Sources/QuickGreetCore/Content/BuiltInNewsSources.swift`:

```swift
import Foundation

public enum BuiltInNewsSources {
    public static let defaults: [NewsSource] = [
        NewsSource(name: "MIT Technology Review", url: URL(string: "https://www.technologyreview.com/feed/")!, topic: .technology),
        NewsSource(name: "Nature News", url: URL(string: "https://www.nature.com/nature.rss")!, topic: .medicalHealth),
        NewsSource(name: "Google AI Blog", url: URL(string: "https://blog.google/technology/ai/rss/")!, topic: .ai)
    ]
}
```

Create `Sources/QuickGreetCore/Content/FeedFetching.swift`:

```swift
import Foundation

public protocol FeedFetching: Sendable {
    func fetch(source: NewsSource) async throws -> [ContentItem]
}

public struct URLSessionFeedFetcher: FeedFetching {
    private let parser: RSSFeedParser

    public init(parser: RSSFeedParser = RSSFeedParser()) {
        self.parser = parser
    }

    public func fetch(source: NewsSource) async throws -> [ContentItem] {
        let (data, _) = try await URLSession.shared.data(from: source.url)
        return try parser.parse(data, sourceName: source.name, topic: source.topic, fetchedAt: Date())
    }
}
```

- [ ] **Step 2: Add AppState cache refresh method**

Modify `Sources/QuickGreetApp/App/AppState.swift` to store a fetcher:

```swift
private let feedFetcher: FeedFetching
```

Add initializer parameter:

```swift
feedFetcher: FeedFetching = URLSessionFeedFetcher()
```

Assign it:

```swift
self.feedFetcher = feedFetcher
```

Add this method:

```swift
func refreshContentCache() {
    Task {
        do {
            let storedSources = try store.fetchNewsSources()
            let sources = storedSources.isEmpty ? BuiltInNewsSources.defaults : storedSources.filter(\.isEnabled)
            var items: [ContentItem] = []
            for source in sources {
                items.append(contentsOf: try await feedFetcher.fetch(source: source))
            }
            let pipeline = ContentPipeline(filter: SensitiveTopicFilter(), ranker: ContentRanker())
            let prepared = pipeline.prepare(items, tags: contacts.flatMap(\.tags), now: Date())
            try store.replaceContentCache(prepared)
            refreshCards()
        } catch {
            errorMessage = "新闻刷新失败，已使用本地模板"
        }
    }
}
```

- [ ] **Step 3: Add refresh button in settings**

Modify `Sources/QuickGreetApp/Views/NewsSourceEditorView.swift` to accept a refresh closure:

```swift
import SwiftUI

struct NewsSourceEditorView: View {
    let onRefresh: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("新闻源")
                .font(.headline)
            Text("第一版内置 AI、科技、医疗健康公开源，并允许在这里添加 RSS 地址。")
                .foregroundStyle(.secondary)
            TextField("https://example.com/feed.xml", text: .constant(""))
                .textFieldStyle(.roundedBorder)
            HStack {
                Button("刷新当天内容", action: onRefresh)
                Button("添加新闻源") {}
                    .disabled(true)
            }
        }
    }
}
```

Modify `SettingsView` call site:

```swift
NewsSourceEditorView {
    appState.refreshContentCache()
}
```

- [ ] **Step 4: Build and commit**

```bash
swift build
swift test
git add Sources/QuickGreetCore/Content Sources/QuickGreetApp
git commit -m "feat: add built-in news cache refresh"
```

Expected: build and tests pass. Network fetch behavior is manual and failure-safe.

---

### Task 14: Final Verification Pass

**Files:**
- Modify only files required by failures found during verification.

- [ ] **Step 1: Run full test suite**

Run:

```bash
swift test
```

Expected: all tests pass.

- [ ] **Step 2: Build executable**

Run:

```bash
swift build
```

Expected: build succeeds.

- [ ] **Step 3: Run the app manually**

Run:

```bash
swift run QuickGreetApp
```

Expected: macOS launches a menu bar item named QuickGreet. Clicking it shows Compact Cards. Settings opens through the app settings scene. Copy buttons place text on the clipboard and record copy actions.

- [ ] **Step 4: Inspect git status**

Run:

```bash
git status --short
```

Expected: no uncommitted changes. If verification required fixes, commit them:

```bash
git add Sources Tests Package.swift
git commit -m "fix: address QuickGreet verification issues"
```

---

## Self-Review

Spec coverage:

- Menu bar app: Tasks 1, 10, 11, 14
- Compact Cards: Task 11
- Settings window: Task 11
- Local data model: Tasks 2, 9
- Local-only privacy and anonymized prompts: Tasks 2, 5
- Weight and coverage-aware selection: Task 3
- RSS/public source pipeline: Tasks 4, 7, 13
- Local template fallback: Task 5
- Model API abstraction and Keychain: Tasks 8, 12
- CSV import/export Pro gate: Task 6
- Fixed sensitive filtering: Task 4
- Free/Pro contact limit: Tasks 2, 6, 10
- Copy logging: Tasks 2, 9, 10, 11

Type consistency:

- `Contact`, `InteractionLog`, `ContentItem`, `NewsSource`, and `LicenseState` are defined before later tasks use them.
- `DataStore` is defined before `AppState` consumes it.
- `Greeting`, `LocalTemplateEngine`, and `PromptBuilder` are defined before model-provider integration.
- `FeedFetching` and `BuiltInNewsSources` are defined before cache refresh uses them.

No planned task requires a remote database, user account, automatic sending, server proxy, search API, or App Store-only release.
