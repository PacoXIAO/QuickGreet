# QuickGreet Design Spec

Date: 2026-05-15
Status: Approved for implementation planning

## Summary

QuickGreet is a native macOS menu bar app for lightweight relationship maintenance. It helps the user periodically contact important people by showing randomized contact cards and copyable greeting messages. The app is designed around WeChat-style conversational sharing: natural, brief, and human, with an emphasis on "I saw something that may interest you" rather than formal blessings.

The first version will be a local-first Swift/SwiftUI app with a pluggable networking layer. It stores contact data locally, uses built-in and user-configured public news sources, supports user-provided model API keys, and leaves room for future server-side model/news proxying.

## Product Direction

QuickGreet runs as a persistent macOS menu bar app. Clicking the menu bar icon opens a compact popover using a card layout. Each opening performs a fresh random draw of contacts. The number of displayed contacts can vary per opening.

Each contact card shows:

- Name
- Category
- Tags
- One generated greeting preview
- Copy greeting
- Copy greeting with link
- Regenerate greeting

Clicking either copy action counts as a completed outreach event for that contact. Showing a card does not count as outreach.

The menu bar icon can show a light badge/count to indicate that there are remaining suggested people to contact, but the app should not send intrusive notifications in the first version.

## Management Experience

QuickGreet uses a separate settings window for management tasks. The menu bar popover stays focused on recommendations and copying.

The settings window manages:

- Contacts
- Categories
- Tags
- Contact weights
- Contact message language
- Local notes
- Enabled/paused state
- News sources
- Model API key
- License state
- CSV import/export, gated as a Pro feature

The first version uses a Chinese app interface. Each contact can have a preferred greeting language, with Chinese as the default.

## Data Model

Long-lived data is stored locally only.

### Contact

- Full name
- Optional surname for anonymized model requests
- Category
- Tags
- Weight from 1 to 10
- Greeting language
- Notes
- Enabled state
- Created at
- Updated at

Contact notes are local-only private context and are not sent to a model.

### Category

- Name
- Default tone boundary

Examples:

- Friend: casual and natural
- Client: restrained and useful
- Family: warm and practical
- Colleague: concise and work-aware

### NewsSource

- Name
- URL
- Topic type: AI, technology, medical health, or general fallback
- Enabled state
- Created at
- Updated at

The first version includes a small set of built-in RSS/public sources and allows users to add high-quality sources in settings.

### InteractionLog

- Contact ID
- Action type
- Timestamp
- Whether the copied message included a link
- Content source type: news, holiday, today-in-history, Google Doodle, local template, or generic fallback

Interaction logs store metadata only. Full generated greetings are not stored long-term.

### DailyContentCache

- Candidate news/events
- Source
- Topic
- URL if available
- Fetched at
- Expiration date

Daily generated content and candidate context are short-lived and expire after the relevant day.

### LicenseState

- Free or Pro
- License provider
- Local cached entitlement state
- Last verified at

API keys are stored in macOS Keychain, not in the normal database.

## Storage

The primary local store should use SwiftData or Core Data. CSV is used for import/export, not as the main database.

Initial CSV fields:

```csv
name,category,tags,weight,language,notes,enabled
张三,朋友,"AI;跑步;上海",5,zh-Hans,"大学同学",true
```

## Privacy Model

QuickGreet is local-first and does not use a remote database.

The app does not send full names, notes, or interaction logs to a model. Model requests can include:

- Surname
- Category
- Tags
- Greeting language
- Selected news/event context

The full name stays local and is only used when displaying cards and constructing the final copied message.

The settings window should include actions for:

- Clearing daily cache
- Exporting contacts as CSV
- Deleting all local data

## Contact Selection Algorithm

QuickGreet balances two goals:

- Fresh randomness on every menu opening
- Monthly coverage across the contact list

The algorithm has two phases.

### Eligibility Phase

The app filters to enabled contacts, then computes eligibility signals:

- Recent copied contacts are temporarily excluded or heavily downweighted
- Contacts not copied this month enter a coverage-priority pool
- Contacts shown recently can be mildly downweighted, but shown does not count as outreach
- Low-weight contacts remain eligible so they can appear at least one to two times per month when feasible

### Weighted Sampling Phase

Each menu opening randomly decides how many contacts to show, for example 2 to 5. It then draws from a mixture of:

- Coverage-priority pool
- Normal weighted pool

The contact weight, from 1 to 10, affects probability. High-weight contacts can appear every few days. Low-weight contacts should still appear occasionally and should not disappear because of low probability alone.

The app treats `copied` as the outreach event because it cannot know whether the user actually sent the message after copying.

## Content Sources

Greeting generation prioritizes:

1. Major daily news in AI, technology, and medical health
2. Global holidays, today-in-history events, and Google Doodle-style signals
3. Local generic greetings

The first version does not depend on a search API. It uses built-in RSS/public sources plus user-configured sources. Search APIs or server-side aggregation can be added later through the pluggable networking layer.

## Sensitive Topic Filtering

The first version uses fixed filtering rules, not per-contact configuration.

The app should avoid:

- Political polarization
- Disasters
- War or violent conflict
- Investment advice
- Frightening medical claims
- Heavy or inappropriate subjects for light outreach

The goal is to select topics that are useful, interesting, and safe to share casually.

## Greeting Generation

Generation uses three fallback levels:

1. AI-generated greeting with news/event context
2. Local template greeting with news/event context
3. Local template greeting with generic context

The intended tone is:

- WeChat-like
- Natural and brief
- Not oily or exaggerated
- More like sharing a relevant item than sending a formal blessing

Categories control tone boundaries. Tags control topic matching.

Each card generates one greeting by default. The user can click "regenerate" to get another version. Regeneration should normally use the same context, but may switch topics if the current context is poor.

Two copy actions are supported:

- Copy greeting only
- Copy greeting plus source link

Both actions count as outreach.

## Technical Architecture

The app is a native Swift/SwiftUI macOS application.

Primary components:

- Menu bar shell: `MenuBarExtra` or `NSStatusItem` with `NSPopover`
- Compact card popover: SwiftUI card list
- Settings window: SwiftUI
- Persistence: SwiftData or Core Data
- Secrets: macOS Keychain
- Networking: URLSession
- RSS parsing: local parser or lightweight dependency
- Content pipeline: fetch, filter, rank, and cache news/events
- Greeting engine: local templates, model requests, anonymization, regeneration
- Picker engine: coverage-priority and weighted random contact selection
- Licensing: StoreKit for App Store, license abstraction for DMG distribution

Network, model, and license providers should be defined behind protocols so future server-side proxying can be added without rewriting the app.

## Distribution

The architecture should respect App Store constraints, but the first public version should prioritize a direct DMG release.

Planned path:

1. Direct DMG release from the website
2. App Store version later if the product stabilizes

The first version should not include:

- Remote database
- User accounts
- Cloud sync
- Server-side contact storage

## Monetization

QuickGreet uses a freemium model.

Free version:

- Up to 10 enabled contacts
- Local templates
- News/event support
- User-provided model API key

Pro version:

- Unlimited enabled contacts
- CSV import/export
- Batch editing
- Statistics view
- More template management

For direct DMG distribution, a Paddle-style license flow is recommended. For App Store distribution, StoreKit and in-app purchase should be used.

If a future version provides server-side model proxying or curated news aggregation, that capability should be priced separately as a subscription or credit system because it creates ongoing operating cost.

## Error Handling

The app should remain useful when external services fail.

- No network: use local templates
- No API key: use local templates and available cached news/event context
- News source failure: fall back to holiday/today-in-history/generic greetings
- Model failure: show a copyable local fallback message
- License check failure: preserve last known local entitlement for a grace period

The menu bar popover should never show an empty card solely because an external service failed.

## First-Version Scope

Included:

- Native macOS menu bar app
- Compact card popover
- Separate settings window
- Local contact management
- Weight-based and coverage-aware selection
- CSV import/export, gated as a Pro feature
- Built-in and user-configured RSS/public news sources
- User-provided model API key
- Keychain storage
- Local template fallback
- Fixed sensitive-topic filtering
- Free/Pro contact limit architecture

Excluded:

- Remote database
- User accounts
- Cloud sync
- Automatic sending
- Per-contact sensitive topic rules
- Search API integration
- Server-side model proxy
- App Store-only release path

## Open Implementation Decisions

These decisions can be made during implementation planning:

- SwiftData versus Core Data
- Exact RSS parser implementation
- First set of built-in news sources
- Exact Pro license provider for DMG
- Exact StoreKit product structure for App Store
- Exact card count distribution per menu opening
