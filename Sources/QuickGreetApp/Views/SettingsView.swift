import QuickGreetCore
import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Bindable var appState: AppState
    @State private var draft = Contact(fullName: "", surname: "", category: "朋友", tags: [], weight: 5)
    @State private var showingLicenseUpgrade = false
    @State private var licenseKey = ""
    @State private var licenseMessage: String?
    @State private var selectedContactCategory: String?
    @State private var showingCategoryRename = false
    @State private var categoryBeingRenamed = ""
    @State private var categoryRenameDraft = ""
    @State private var showingClearContactsConfirmation = false
    @AppStorage("contact.categoryOrder") private var contactCategoryOrder = ""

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

            Button {
                NSApp.terminate(nil)
            } label: {
                Label("退出程序", systemImage: "xmark")
            }
            .buttonStyle(.bordered)
            .padding(.bottom, 12)
        }
        .frame(width: 720, height: 520)
        .task {
            appState.reload()
        }
    }

    private var contactsTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            ContactEditorView(contact: $draft) {
                let savedContact = normalizedDraft()
                if appState.saveContact(savedContact) {
                    let nextCategory = nextDraftCategory(after: savedContact)
                    selectedContactCategory = nextCategory
                    draft = Contact(
                        fullName: "",
                        surname: "",
                        category: nextCategory,
                        tags: [],
                        weight: 5
                    )
                }
            }

            HStack {
                Button {
                    showingClearContactsConfirmation = true
                } label: {
                    Label("清除所有联系人", systemImage: "trash")
                        .foregroundStyle(.red)
                }
                .buttonStyle(.bordered)
                .disabled(appState.contacts.isEmpty)

                Spacer()

                Button {
                    importContactsCSV()
                } label: {
                    Label("导入 CSV", systemImage: "square.and.arrow.down")
                }
                .buttonStyle(.bordered)

                Button {
                    exportContactsCSV()
                } label: {
                    Label("导出 CSV", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.bordered)
                .disabled(appState.contacts.isEmpty)
            }

            Divider()

            contactCategoryBrowser
        }
        .padding()
        .sheet(isPresented: $showingClearContactsConfirmation) {
            clearContactsConfirmationSheet
        }
    }

    private var clearContactsConfirmationSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("危险操作", systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundStyle(.red)

            Text("将清除所有联系人，当前联系人列表会被清空。此操作不可撤销。")
                .font(.callout)
                .foregroundStyle(.red)

            Text("新闻源、模型设置和许可信息不会被清除。")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack {
                Spacer()

                Button("取消") {
                    showingClearContactsConfirmation = false
                }

                Button(role: .destructive) {
                    if appState.deleteAllContacts() {
                        selectedContactCategory = nil
                        contactCategoryOrder = ""
                        draft = Contact(fullName: "", surname: "", category: "朋友", tags: [], weight: 5)
                        showingClearContactsConfirmation = false
                    }
                } label: {
                    Text("确认清除")
                        .foregroundStyle(.red)
                }
            }
        }
        .padding(20)
        .frame(width: 380)
    }

    private var contactCategoryBrowser: some View {
        let groups = groupedContacts
        let activeCategory = if let selectedContactCategory,
                                groups.contains(where: { $0.category == selectedContactCategory }) {
            selectedContactCategory
        } else {
            groups.first?.category
        }
        let contacts = groups.first { $0.category == activeCategory }?.contacts ?? []

        return HStack(spacing: 0) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(groups, id: \.category) { group in
                        Button {
                            selectedContactCategory = group.category
                            draft.category = group.category
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "line.3.horizontal")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .help("拖动调整分类顺序")

                                Text(group.category)
                                    .font(.subheadline)
                                    .fontWeight(group.category == activeCategory ? .semibold : .regular)
                                    .lineLimit(1)

                                Spacer(minLength: 6)

                                Text("\(group.contacts.count)")
                                    .font(.caption2)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.secondary.opacity(0.12))
                                    .clipShape(Capsule())
                            }
                            .foregroundStyle(group.category == activeCategory ? categoryColor(group.category) : .primary)
                            .padding(.horizontal, 10)
                            .frame(height: 36)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .background {
                            if group.category == activeCategory {
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(categoryColor(group.category).opacity(0.14))
                            }
                        }
                        .draggable(group.category)
                        .dropDestination(for: String.self) { droppedCategories, _ in
                            guard let sourceCategory = droppedCategories.first else {
                                return false
                            }

                            moveContactCategory(sourceCategory, before: group.category)
                            return true
                        }
                        .contextMenu {
                            Button {
                                beginRenameCategory(group.category)
                            } label: {
                                Label("重命名", systemImage: "pencil")
                            }
                        }
                    }
                }
                .padding(6)
            }
            .frame(width: 150)
            .background(Color.secondary.opacity(0.08))

            Divider()

            ScrollView {
                LazyVStack(spacing: 0) {
                    if contacts.isEmpty {
                        ContentUnavailableView("暂无联系人", systemImage: "person.crop.circle.badge.plus")
                            .frame(maxWidth: .infinity, minHeight: 160)
                    } else {
                        ForEach(contacts) { contact in
                            contactRow(contact)

                            if contact.id != contacts.last?.id {
                                Divider()
                                    .padding(.leading, 10)
                            }
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(Color.secondary.opacity(0.18))
        }
        .sheet(isPresented: $showingCategoryRename) {
            categoryRenameSheet
        }
    }

    private var categoryRenameSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("重命名分类")
                .font(.headline)

            TextField("分类名称", text: $categoryRenameDraft)
                .textFieldStyle(.roundedBorder)
                .frame(width: 320)

            HStack {
                Spacer()

                Button("取消") {
                    showingCategoryRename = false
                }

                Button("保存") {
                    commitCategoryRename()
                }
                .buttonStyle(.borderedProminent)
                .disabled(categoryRenameDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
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

                if !appState.license.isPro {
                    Button {
                        licenseKey = ""
                        licenseMessage = nil
                        showingLicenseUpgrade = true
                    } label: {
                        Label("升级", systemImage: "arrow.up.circle")
                    }
                    .buttonStyle(.borderedProminent)
                }
            }

            Section("模型生成") {
                Picker("服务商", selection: $appState.modelProviderID) {
                    ForEach(ModelProviderPreset.allCases) { preset in
                        Text(preset.title).tag(preset.id)
                    }
                }
                .onChange(of: appState.modelProviderID) { oldValue, newValue in
                    appState.applyModelProviderPreset(newValue, previousProviderID: oldValue)
                }

                TextField("Base URL", text: $appState.modelBaseURL)
                    .textFieldStyle(.roundedBorder)

                TextField("模型名称", text: $appState.modelName)
                    .textFieldStyle(.roundedBorder)

                TextField("API Key", text: $appState.apiKey)
                    .textFieldStyle(.roundedBorder)

                HStack {
                    Button {
                        appState.saveModelSettings()
                        appState.saveAPIKey()
                    } label: {
                        Label("保存模型设置", systemImage: "checkmark")
                    }
                    .buttonStyle(.bordered)
                    .foregroundStyle(.primary)
                    .tint(.accentColor)

                    Button {
                        appState.saveModelSettings()
                        appState.saveAPIKey()
                        appState.testModelConnection()
                    } label: {
                        if appState.isTestingModelConnection {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Label("测试连接", systemImage: "bolt.horizontal")
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(appState.isTestingModelConnection)

                    Text("API Key 按服务商存 Keychain，模型名称和地址只保存在本机。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if let message = appState.modelConnectionMessage {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(message.hasPrefix("连接状态：连接成功") ? .green : .secondary)
                }
            }
        }
        .formStyle(.grouped)
        .padding()
        .sheet(isPresented: $showingLicenseUpgrade) {
            licenseUpgradeSheet
        }
    }

    private var licenseUpgradeSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("升级到 Pro")
                .font(.headline)

            Text("请输入购买后获得的许可证密钥。")
                .font(.caption)
                .foregroundStyle(.secondary)

            TextField("粘贴许可证密钥", text: $licenseKey)
                .textFieldStyle(.roundedBorder)
                .frame(width: 360)

            if let licenseMessage {
                Text(licenseMessage)
                    .font(.caption)
                    .foregroundStyle(licenseMessage.hasPrefix("升级成功") ? .green : .red)
            }

            HStack {
                Spacer()

                Button("取消") {
                    showingLicenseUpgrade = false
                }

                Button("升级") {
                    if appState.applyLicenseKey(licenseKey) {
                        licenseMessage = "升级成功，CSV 导入导出已解锁"
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            showingLicenseUpgrade = false
                        }
                    } else {
                        licenseMessage = appState.errorMessage ?? "密钥无效"
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(licenseKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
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

    private func nextDraftCategory(after contact: Contact) -> String {
        let category = contact.category.trimmingCharacters(in: .whitespacesAndNewlines)
        return category.isEmpty ? "朋友" : category
    }

    private var groupedContacts: [(category: String, contacts: [Contact])] {
        let groups = Dictionary(grouping: appState.contacts) { contact in
            let category = contact.category.trimmingCharacters(in: .whitespacesAndNewlines)
            return category.isEmpty ? "未分类" : category
        }

        return orderedCategories(from: groups.keys).map { category in
            let contacts = (groups[category] ?? []).sorted { lhs, rhs in
                if lhs.weight != rhs.weight {
                    return lhs.weight > rhs.weight
                }
                if lhs.fullName != rhs.fullName {
                    return lhs.fullName.localizedStandardCompare(rhs.fullName) == .orderedAscending
                }
                if lhs.isEnabled != rhs.isEnabled {
                    return lhs.isEnabled && !rhs.isEnabled
                }
                return lhs.createdAt < rhs.createdAt
            }
            return (category, contacts)
        }
    }

    private func orderedCategories(from categories: Dictionary<String, [Contact]>.Keys) -> [String] {
        let categorySet = Set(categories)
        let savedOrder = contactCategoryOrder
            .split(separator: "\n")
            .map(String.init)
            .filter { categorySet.contains($0) }
        let savedSet = Set(savedOrder)
        let newCategories = categories
            .filter { !savedSet.contains($0) }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }

        return savedOrder + newCategories
    }

    private func moveContactCategory(_ sourceCategory: String, before destinationCategory: String) {
        guard sourceCategory != destinationCategory else {
            return
        }

        var categories = groupedContacts.map(\.category)
        guard let sourceIndex = categories.firstIndex(of: sourceCategory),
              let destinationIndex = categories.firstIndex(of: destinationCategory)
        else {
            return
        }

        let movedCategory = categories.remove(at: sourceIndex)
        let adjustedDestinationIndex = sourceIndex < destinationIndex ? destinationIndex - 1 : destinationIndex
        categories.insert(movedCategory, at: adjustedDestinationIndex)
        contactCategoryOrder = categories.joined(separator: "\n")
        selectedContactCategory = sourceCategory
    }

    private func beginRenameCategory(_ category: String) {
        categoryBeingRenamed = category
        categoryRenameDraft = category
        showingCategoryRename = true
    }

    private func commitCategoryRename() {
        let oldCategory = categoryBeingRenamed
        let newCategory = categoryRenameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard oldCategory != newCategory else {
            showingCategoryRename = false
            return
        }

        guard appState.renameContactCategory(from: oldCategory, to: newCategory) else {
            return
        }

        updateCategoryOrderAfterRename(from: oldCategory, to: newCategory)
        if selectedContactCategory == oldCategory {
            selectedContactCategory = newCategory
        }
        if draft.category.trimmingCharacters(in: .whitespacesAndNewlines) == oldCategory {
            draft.category = newCategory
        }
        showingCategoryRename = false
    }

    private func updateCategoryOrderAfterRename(from oldCategory: String, to newCategory: String) {
        var seen = Set<String>()
        let categories = contactCategoryOrder
            .split(separator: "\n")
            .map { String($0) == oldCategory ? newCategory : String($0) }
            .filter { seen.insert($0).inserted }
        contactCategoryOrder = categories.joined(separator: "\n")
    }

    private func exportContactsCSV() {
        guard appState.canUseCSVImportExport else {
            appState.errorMessage = "CSV 导入导出是 Pro 功能，请先升级"
            showingLicenseUpgrade = true
            return
        }

        do {
            let csv = try ContactCSVCodec().encode(appState.contacts)
            let panel = NSSavePanel()
            panel.title = "导出联系人"
            panel.nameFieldStringValue = "QuickGreet-Contacts.csv"
            panel.canCreateDirectories = true
            panel.allowedContentTypes = [.commaSeparatedText]

            guard panel.runModal() == .OK,
                  let url = panel.url
            else {
                return
            }

            try csv.write(to: url, atomically: true, encoding: .utf8)
            appState.errorMessage = nil
        } catch {
            appState.errorMessage = "导出联系人失败"
        }
    }

    private func importContactsCSV() {
        guard appState.canUseCSVImportExport else {
            appState.errorMessage = "CSV 导入导出是 Pro 功能，请先升级"
            showingLicenseUpgrade = true
            return
        }

        do {
            let panel = NSOpenPanel()
            panel.title = "导入联系人"
            panel.allowsMultipleSelection = false
            panel.canChooseDirectories = false
            panel.allowedContentTypes = [.commaSeparatedText, .plainText, .text]

            guard panel.runModal() == .OK,
                  let url = panel.url
            else {
                return
            }

            let csv = try String(contentsOf: url, encoding: .utf8)
            let contacts = try ContactCSVCodec().decode(csv)
            appState.importContacts(contacts)
        } catch {
            appState.errorMessage = "导入联系人失败，请检查 CSV 格式"
        }
    }

    private func tagColor(_ index: Int) -> Color {
        let palette: [Color] = [.blue, .green, .orange, .purple, .pink, .teal]
        return palette[index % palette.count]
    }

    private func categoryColor(_ category: String) -> Color {
        let palette: [Color] = [.blue, .green, .orange, .purple, .pink, .teal, .indigo, .mint]
        let value = category.unicodeScalars.reduce(0) { partial, scalar in
            partial + Int(scalar.value)
        }
        return palette[value % palette.count]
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
