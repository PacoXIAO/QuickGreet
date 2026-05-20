import QuickGreetCore
import SwiftUI

struct SettingsView: View {
    @Bindable var appState: AppState
    @State private var draft = Contact(fullName: "", surname: "", category: "朋友", tags: [], weight: 5)

    var body: some View {
        VStack(spacing: 0) {
            if let error = appState.errorMessage {
                Label(error, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding([.top, .horizontal])
            }

            TabView {
                contactsTab
                    .tabItem { Label("联系人", systemImage: "person.2") }

                NewsSourceEditorView(appState: appState)
                    .padding()
                    .tabItem { Label("新闻源", systemImage: "newspaper") }

                modelAndLicenseTab
                    .tabItem { Label("许可", systemImage: "key") }
            }
        }
        .frame(width: 720, height: 520)
        .task {
            appState.reload()
        }
    }

    private var contactsTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            ContactEditorView(contact: $draft) {
                if appState.saveContact(normalizedDraft()) {
                    draft = Contact(fullName: "", surname: "", category: "朋友", tags: [], weight: 5)
                }
            }

            Divider()

            List {
                ForEach(groupedContacts, id: \.category) { group in
                    Section(group.category) {
                        ForEach(group.contacts) { contact in
                            contactRow(contact)
                        }
                    }
                }
            }
        }
        .padding()
    }

    private func contactRow(_ contact: Contact) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(contact.fullName)
                    .font(.headline)
                HStack(spacing: 6) {
                    Text("权重 \(contact.weight)")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    ForEach(Array(contact.tags.prefix(6).enumerated()), id: \.offset) { index, tag in
                        TagChip(title: tag, color: tagColor(index))
                    }
                }
            }

            Spacer()

            Toggle("启用", isOn: Binding(
                get: { contact.isEnabled },
                set: { isEnabled in
                    var updated = contact
                    updated.isEnabled = isEnabled
                    appState.saveContact(updated)
                }
            ))
            .labelsHidden()

            Button {
                draft = contact
            } label: {
                Image(systemName: "pencil")
            }
            .help("编辑")

            Button(role: .destructive) {
                appState.deleteContact(contact)
            } label: {
                Image(systemName: "trash")
            }
            .help("删除")
        }
        .padding(.vertical, 4)
    }

    private var modelAndLicenseTab: some View {
        Form {
            Section("许可") {
                LabeledContent("当前版本") {
                    Text(appState.license.isPro ? "Pro" : "Free")
                }

                LabeledContent("联系人限制") {
                    if let limit = appState.license.enabledContactLimit {
                        Text("最多启用 \(limit) 个")
                    } else {
                        Text("不限")
                    }
                }
            }

            Section("模型生成") {
                Picker("服务商", selection: $appState.modelProviderID) {
                    ForEach(ModelProviderPreset.allCases) { preset in
                        Text(preset.title).tag(preset.id)
                    }
                }
                .onChange(of: appState.modelProviderID) { _, newValue in
                    appState.applyModelProviderPreset(newValue)
                }

                TextField("Base URL", text: $appState.modelBaseURL)
                    .textFieldStyle(.roundedBorder)

                TextField("模型名称", text: $appState.modelName)
                    .textFieldStyle(.roundedBorder)

                SecureField("API Key", text: $appState.apiKey)

                HStack {
                    Button {
                        appState.saveModelSettings()
                        appState.saveAPIKey()
                    } label: {
                        Label("保存模型设置", systemImage: "checkmark")
                    }
                    .buttonStyle(.borderedProminent)

                    Text("API Key 存 Keychain，模型名称和地址只保存在本机。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    private func normalizedDraft() -> Contact {
        let fullName = draft.fullName.trimmingCharacters(in: .whitespacesAndNewlines)
        let surname = draft.surname.trimmingCharacters(in: .whitespacesAndNewlines)
        var contact = draft
        contact.fullName = fullName
        contact.surname = surname.isEmpty ? String(fullName.prefix(1)) : surname
        contact.category = contact.category.trimmingCharacters(in: .whitespacesAndNewlines)
        contact.tags = contact.tags.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        contact.notes = ""
        contact.languageCode = inferredLanguageCode(from: fullName)
        return contact
    }

    private var groupedContacts: [(category: String, contacts: [Contact])] {
        let groups = Dictionary(grouping: appState.contacts) { contact in
            let category = contact.category.trimmingCharacters(in: .whitespacesAndNewlines)
            return category.isEmpty ? "未分类" : category
        }

        return groups.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending }.map { category in
            let contacts = (groups[category] ?? []).sorted { lhs, rhs in
                if lhs.isEnabled != rhs.isEnabled {
                    return lhs.isEnabled && !rhs.isEnabled
                }
                if lhs.fullName != rhs.fullName {
                    return lhs.fullName.localizedStandardCompare(rhs.fullName) == .orderedAscending
                }
                return lhs.createdAt < rhs.createdAt
            }
            return (category, contacts)
        }
    }

    private func tagColor(_ index: Int) -> Color {
        let palette: [Color] = [.blue, .green, .orange, .purple, .pink, .teal]
        return palette[index % palette.count]
    }

    private func inferredLanguageCode(from name: String) -> String {
        name.unicodeScalars.contains { scalar in
            (0x4E00...0x9FFF).contains(Int(scalar.value))
        } ? "zh-Hans" : "en"
    }
}

private struct TagChip: View {
    let title: String
    let color: Color

    var body: some View {
        Text(title)
            .font(.caption2)
            .fontWeight(.medium)
            .lineLimit(1)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .foregroundStyle(color)
            .background(color.opacity(0.14))
            .clipShape(Capsule())
    }
}
