import QuickGreetCore
import SwiftUI

struct ContactCardView: View {
    let card: AppState.Card
    let onCopy: () -> Void
    let onCopyLink: () -> Void
    let onRegenerate: () -> Void
    let onGreetingChange: (String) -> Void
    @State private var isEditingGreeting = false
    @State private var draftGreetingText = ""
    @FocusState private var greetingEditorFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(displayName)
                    .font(.headline)
                    .lineLimit(1)

                Text(card.contact.category)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                if card.isGeneratingModelGreeting {
                    HStack(spacing: 4) {
                        ProgressView()
                            .controlSize(.small)
                        Text("大模型生成中……")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .help("正在用大模型生成")
                } else {
                    Text(card.generatedByModel ? "模型" : "本地")
                        .font(.caption2)
                        .foregroundStyle(card.generatedByModel ? .green : .secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background((card.generatedByModel ? Color.green : Color.secondary).opacity(0.12))
                        .clipShape(Capsule())
                        .help(card.generatedByModel ? "由大模型生成" : "由本地模板生成")
                }

                Spacer()

                Text("本月 \(card.monthlyOutreachCount) 次")
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.secondary.opacity(0.12))
                    .clipShape(Capsule())

                if card.copied {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .help("已复制")
                }
            }

            if !card.contact.tags.isEmpty {
                Text(card.contact.tags.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            if isEditingGreeting {
                TextEditor(text: $draftGreetingText)
                    .font(.callout)
                    .focused($greetingEditorFocused)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 72, maxHeight: 96)
                    .padding(6)
                    .background(Color.secondary.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay {
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(Color.secondary.opacity(0.18), lineWidth: 1)
                    }
                    .onChange(of: draftGreetingText) { _, newValue in
                        onGreetingChange(newValue)
                    }
            } else {
                Button {
                    beginEditingGreeting()
                } label: {
                    Text(card.greeting.text)
                        .font(.callout)
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(5)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("点击编辑问候语")
            }

            HStack(spacing: 8) {
                Button {
                    if isEditingGreeting {
                        onGreetingChange(draftGreetingText)
                    }
                    onCopy()
                } label: {
                    Label("复制", systemImage: "doc.on.doc")
                }

                Button {
                    onCopyLink()
                } label: {
                    Label("复制链接", systemImage: "link")
                }
                .disabled(card.greeting.link == nil)

                Spacer()

                if isEditingGreeting {
                    Button {
                        onGreetingChange(draftGreetingText)
                        isEditingGreeting = false
                    } label: {
                        Image(systemName: "checkmark")
                    }
                    .help("完成编辑")
                } else {
                    Button {
                        beginEditingGreeting()
                    } label: {
                        Image(systemName: "pencil")
                    }
                    .help("编辑问候语")
                }

                Button {
                    onRegenerate()
                } label: {
                    Image(systemName: "wand.and.stars")
                }
                .help(card.isGeneratingModelGreeting ? "大模型生成中，请稍候再换一句" : "换一句；模型可用时优先使用已生成结果")
            }
            .buttonStyle(.bordered)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.secondary.opacity(0.18), lineWidth: 1)
        }
        .onAppear {
            draftGreetingText = card.greeting.text
        }
        .onChange(of: card.greeting.text) { _, newValue in
            if !isEditingGreeting {
                draftGreetingText = newValue
            }
        }
    }

    private var displayName: String {
        let fullName = card.contact.fullName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !fullName.isEmpty {
            return fullName
        }

        let surname = card.contact.surname.trimmingCharacters(in: .whitespacesAndNewlines)
        return surname.isEmpty ? "联系人" : "\(surname)好"
    }

    private func beginEditingGreeting() {
        draftGreetingText = card.greeting.text
        isEditingGreeting = true
        DispatchQueue.main.async {
            greetingEditorFocused = true
        }
    }
}
