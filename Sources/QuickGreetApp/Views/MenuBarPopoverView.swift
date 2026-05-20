import AppKit
import SwiftUI

struct MenuBarPopoverView: View {
    @Bindable var appState: AppState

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
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help("刷新推荐")

                SettingsLink {
                    Image(systemName: "gearshape")
                }
                .buttonStyle(.borderless)
                .help("设置")

                Button {
                    NSApp.terminate(nil)
                } label: {
                    Image(systemName: "power")
                }
                .buttonStyle(.borderless)
                .help("退出 QuickGreet")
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
                                onCopyWithLink: { appState.copy(cardID: card.id, includeLink: true) },
                                onRegenerate: { appState.regenerate(cardID: card.id) }
                            )
                        }
                    }
                    .padding(.vertical, 1)
                }
                .frame(width: 360)
                .frame(minHeight: 240, maxHeight: 420)
            }
        }
        .frame(width: 384)
        .padding(12)
        .task {
            appState.reload()
            if appState.cards.isEmpty {
                appState.refreshCards()
            }
        }
    }
}
