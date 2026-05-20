import QuickGreetCore
import SwiftUI

struct ContactEditorView: View {
    @Binding var contact: Contact
    let onSave: () -> Void
    @State private var tagText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                TextField("姓名", text: $contact.fullName)
                    .textFieldStyle(.roundedBorder)

                TextField("分类", text: $contact.category)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 160)
            }

            HStack(spacing: 12) {
                TextField("标签：AI, 跑步, 上海", text: $tagText)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: tagText) { _, newValue in
                        contact.tags = newValue
                            .split(separator: ",")
                            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                            .filter { !$0.isEmpty }
                    }

                Stepper(value: $contact.weight, in: 1...10) {
                    Text("权重 \(contact.weight)")
                        .monospacedDigit()
                        .frame(width: 58, alignment: .leading)
                }
                .frame(width: 128)

                Toggle("启用", isOn: $contact.isEnabled)
                    .frame(width: 72)

                Button {
                    onSave()
                } label: {
                    Label("保存", systemImage: "checkmark")
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
                .disabled(contact.fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .onAppear {
            tagText = contact.tags.joined(separator: ", ")
        }
        .onChange(of: contact.id) { _, _ in
            tagText = contact.tags.joined(separator: ", ")
        }
    }
}
