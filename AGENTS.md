# AGENTS.md

This file gives coding agents project-specific guidance for working in this
repository. Follow these instructions together with any direct user request.

## Project Overview

QuickGreet is a native macOS menu bar app built with Swift Package Manager.
It is local-first and focused on lightweight relationship maintenance:
randomized contact cards, copyable greetings, local persistence, RSS/news
content, and optional model-based greeting generation.

The first version targets macOS 14 and uses a Chinese app interface.

## Repository Layout

- `Package.swift`: SwiftPM package definition.
- `Sources/QuickGreetCore`: Core business logic, models, persistence, CSV,
  content fetching/ranking, licensing, prompt building, and greeting generation.
- `Sources/QuickGreetApp`: SwiftUI/macOS app entry point, app state, delegate,
  bootstrap, and views.
- `Tests/QuickGreetCoreTests`: Unit tests for the core target.
- `docs/superpowers/specs`: Product/design specs.
- `docs/superpowers/plans`: Implementation plans.
- `scripts/run-debug-app.sh`: Builds and opens a debug `.app` bundle.

## Common Commands

Run from the repository root:

```sh
swift build
swift test
./scripts/run-debug-app.sh
```

Use `swift test` as the default verification command for core behavior changes.
Use `./scripts/run-debug-app.sh` only when app-level behavior or UI launch needs
manual verification.

## Coding Guidelines

- Prefer small, surgical changes that directly serve the user request.
- Match the existing Swift style and file organization.
- Keep domain logic in `QuickGreetCore` when it can be independent of SwiftUI.
- Keep UI-specific state and presentation in `QuickGreetApp`.
- Do not add abstractions, configuration, or new dependencies unless the current
  task clearly needs them.
- Do not refactor adjacent code just because it could be cleaner.
- Remove only unused imports, variables, or helpers introduced by your own
  change.
- Preserve local-first privacy expectations: contact notes are private local
  context and must not be sent to model providers.

## Testing Expectations

When fixing or adding behavior in `QuickGreetCore`:

- Add or update focused tests in `Tests/QuickGreetCoreTests`.
- Prefer tests that reproduce the bug or cover the requested behavior before
  changing broad implementation details.
- Run `swift test` before finishing, unless the user explicitly says not to or
  the environment prevents it.

When changing app UI:

- Keep views focused and consistent with the existing SwiftUI structure.
- Avoid moving business logic into views if it belongs in the core target.
- Build with `swift build`; launch the debug app only when useful for the task.

## Product Constraints

- The app should remain lightweight and non-intrusive.
- Copying a greeting counts as outreach; merely showing a card does not.
- Built-in behavior should remain useful without requiring a server.
- CSV import/export and other Pro-only features should respect license gating.
- Greeting text should be brief, natural, and appropriate to the contact's
  category and preferred language.

## Execution Discipline

Before implementing non-trivial changes:

1. State assumptions and success criteria.
2. Identify the smallest files that need to change.
3. Implement the minimal behavior.
4. Verify with the narrowest relevant command.

If the request is ambiguous, ask a clarifying question before editing. If there
are multiple reasonable interpretations, name them instead of silently choosing.

## Safety Rules

- Do not run destructive git or filesystem commands unless the user explicitly
  asks for them.
- If bulk deletion of files or directories appears necessary, stop immediately
  and ask the user. If appropriate, let the user delete them manually.
- Do not overwrite or revert unrelated user changes.
- Do not edit generated build output under `.build`.
- Do not introduce network calls in tests unless the test is explicitly about a
  networking boundary and is made deterministic.

