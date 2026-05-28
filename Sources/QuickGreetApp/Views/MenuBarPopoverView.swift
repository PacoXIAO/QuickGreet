import AppKit
import SwiftUI

struct MenuBarPopoverView: View {
    @Bindable var appState: AppState
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("QuickGreet")
                        .font(.headline)
                    Text("\(appState.cards.count) 个今日推荐")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    appState.refreshCards()
                } label: {
                    Image(systemName: "person.2.wave.2")
                }
                .buttonStyle(.borderless)
                .help("换一批需要问候的人员名单")

                Button {
                    openSettingsInFront()
                } label: {
                    Image(systemName: "gearshape")
                }
                .buttonStyle(.borderless)
                .help("设置")

            }

            if let error = appState.errorMessage {
                Label(error, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            if appState.cards.isEmpty {
                ContentUnavailableView(
                    "暂无推荐",
                    systemImage: "person.crop.circle.badge.plus",
                    description: Text("在设置中添加并启用联系人。")
                )
                .frame(width: 360, height: 220)
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(appState.cards) { card in
                            ContactCardView(
                                card: card,
                                onCopy: { appState.copy(cardID: card.id) },
                                onCopyLink: { appState.copyLink(cardID: card.id) },
                                onRegenerate: { appState.regenerate(cardID: card.id) },
                                onGreetingChange: { appState.updateGreeting(cardID: card.id, text: $0) }
                            )
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 1)
                }
                .scrollIndicators(.visible)
                .frame(maxWidth: .infinity)
                .frame(height: recommendedListHeight)
            }
        }
        .frame(width: 384, alignment: .leading)
        .padding(12)
        .task {
            appState.reload()
            if appState.cards.isEmpty {
                appState.refreshContentCache()
            }
        }
    }

    private var recommendedListHeight: CGFloat {
        let visibleCount = min(max(appState.cards.count, 1), 5)
        let rowHeight: CGFloat = 132
        let spacing: CGFloat = 8
        return CGFloat(visibleCount) * rowHeight + CGFloat(max(visibleCount - 1, 0)) * spacing
    }

    private func openSettingsInFront() {
        NSApp.activate(ignoringOtherApps: true)
        openSettings()

        for delay in [0.05, 0.2, 0.5] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                NSApp.activate(ignoringOtherApps: true)
                bringSettingsWindowToFront()
            }
        }
    }

    private func bringSettingsWindowToFront() {
        let candidate = NSApp.windows.last { window in
            window.isVisible
                && !window.isMiniaturized
                && window.canBecomeKey
                && window.level == .normal
        }

        candidate?.makeKeyAndOrderFront(nil)
        candidate?.orderFrontRegardless()
    }
}
