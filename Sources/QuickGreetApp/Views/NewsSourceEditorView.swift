import QuickGreetCore
import SwiftUI

struct NewsSourceEditorView: View {
    @Bindable var appState: AppState
    @State private var draftName = ""
    @State private var draftURL = ""
    @State private var draftTopic: NewsTopic = .technology
    @State private var draftEnabled = true
    @State private var editingID: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Form {
                TextField("名称", text: $draftName)
                TextField("RSS URL", text: $draftURL)

                Picker("主题", selection: $draftTopic) {
                    ForEach(NewsTopic.allCases, id: \.self) { topic in
                        Text(label(for: topic)).tag(topic)
                    }
                }

                Toggle("启用", isOn: $draftEnabled)

                HStack {
                    Button {
                        saveDraft()
                    } label: {
                        Label(editingID == nil ? "添加新闻源" : "保存新闻源", systemImage: "plus")
                    }
                    .disabled(!canSave)

                    Button("清空") {
                        resetDraft()
                    }

                    Spacer()

                    Button {
                        appState.refreshContentCache()
                    } label: {
                        Label("刷新内容", systemImage: "arrow.clockwise")
                    }
                }
            }
            .formStyle(.grouped)

            List(sortedNewsSources) { source in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(source.name)
                            .font(.headline)
                        Text("\(label(for: source.topic)) · \(source.url.absoluteString)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer()

                    Toggle("", isOn: Binding(
                        get: { source.isEnabled },
                        set: { isEnabled in
                            appState.setNewsSourceEnabled(sourceID: source.id, isEnabled: isEnabled)
                        }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .transaction { transaction in
                        transaction.animation = .easeInOut(duration: 0.12)
                    }

                    Button {
                        edit(source)
                    } label: {
                        Image(systemName: "pencil")
                    }
                    .help("编辑")

                    Button {
                        appState.deleteNewsSource(source)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .help("删除")
                }
                .padding(.vertical, 4)
            }
        }
    }

    private var canSave: Bool {
        !draftName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && validFeedURL != nil
    }

    private var sortedNewsSources: [NewsSource] {
        appState.newsSources.sorted { lhs, rhs in
            let lhsChinese = containsChinese(lhs.name)
            let rhsChinese = containsChinese(rhs.name)
            if lhsChinese != rhsChinese {
                return lhsChinese && !rhsChinese
            }

            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }

    private func saveDraft() {
        guard let url = validFeedURL else { return }
        let now = Date()
        let source = NewsSource(
            id: editingID ?? UUID(),
            name: draftName.trimmingCharacters(in: .whitespacesAndNewlines),
            url: url,
            topic: draftTopic,
            isEnabled: draftEnabled,
            createdAt: now,
            updatedAt: now
        )
        if appState.saveNewsSource(source) {
            resetDraft()
        }
    }

    private func edit(_ source: NewsSource) {
        editingID = source.id
        draftName = source.name
        draftURL = source.url.absoluteString
        draftTopic = source.topic
        draftEnabled = source.isEnabled
    }

    private func resetDraft() {
        editingID = nil
        draftName = ""
        draftURL = ""
        draftTopic = .technology
        draftEnabled = true
    }

    private var validFeedURL: URL? {
        let trimmed = draftURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme),
              url.host != nil else {
            return nil
        }

        return url
    }

    private func label(for topic: NewsTopic) -> String {
        switch topic {
        case .ai:
            return "AI"
        case .technology:
            return "科技"
        case .medicalHealth:
            return "医疗健康"
        case .generalFallback:
            return "通用"
        }
    }

    private func containsChinese(_ value: String) -> Bool {
        value.unicodeScalars.contains { scalar in
            (0x4E00...0x9FFF).contains(Int(scalar.value))
        }
    }
}
