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

                licenseTab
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

            List(appState.contacts) { contact in
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(contact.fullName)
                            .font(.headline)
                        Text(contactSummary(contact))
                            .font(.caption)
                            .foregroundStyle(.secondary)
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
        }
        .padding()
    }

    private var licenseTab: some View {
        Form {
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

            SecureField("模型 API Key", text: $appState.apiKey)
            Button {
                appState.saveAPIKey()
            } label: {
                Label("保存 API Key", systemImage: "key")
            }

            Text("API Key 保存在 macOS Keychain。")
                .font(.caption)
                .foregroundStyle(.secondary)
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
        return contact
    }

    private func contactSummary(_ contact: Contact) -> String {
        let tags = contact.tags.isEmpty ? "无标签" : contact.tags.joined(separator: " · ")
        return "\(contact.category) · \(tags) · 权重 \(contact.weight)"
    }
}
