import QuickGreetCore
import SwiftUI

struct ContactEditorView: View {
    @Binding var contact: Contact
    let onSave: () -> Void
    @State private var tagText = ""

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
            GridRow {
                Text("姓名")
                TextField("张三", text: $contact.fullName)
                    .textFieldStyle(.roundedBorder)

                Text("分类")
                TextField("朋友", text: $contact.category)
                    .textFieldStyle(.roundedBorder)
            }

            GridRow {
                Text("姓氏")
                TextField("张", text: $contact.surname)
                    .textFieldStyle(.roundedBorder)

                Text("语言")
                TextField("zh-Hans", text: $contact.languageCode)
                    .textFieldStyle(.roundedBorder)
            }

            GridRow {
                Text("标签")
                TextField("AI, 跑步, 上海", text: $tagText)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: tagText) { _, newValue in
                        contact.tags = newValue
                            .split(separator: ",")
                            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                            .filter { !$0.isEmpty }
                    }

                Text("权重")
                Stepper(value: $contact.weight, in: 1...10) {
                    Text("\(contact.weight)")
                        .frame(minWidth: 20, alignment: .trailing)
                }
            }

            GridRow {
                Text("备注")
                TextField("只保存在本地", text: $contact.notes)
                    .textFieldStyle(.roundedBorder)

                Toggle("启用", isOn: $contact.isEnabled)

                Button {
                    onSave()
                } label: {
                    Label("保存", systemImage: "square.and.arrow.down")
                }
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
