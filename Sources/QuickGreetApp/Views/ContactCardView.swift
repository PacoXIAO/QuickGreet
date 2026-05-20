import SwiftUI

struct ContactCardView: View {
    let card: AppState.Card
    let onCopy: () -> Void
    let onCopyWithLink: () -> Void
    let onRegenerate: () -> Void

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

                Spacer()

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

            Text(card.greeting.text)
                .font(.callout)
                .lineLimit(5)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Button {
                    onCopy()
                } label: {
                    Label("复制", systemImage: "doc.on.doc")
                }

                Button {
                    onCopyWithLink()
                } label: {
                    Label("复制链接", systemImage: "link")
                }
                .disabled(card.greeting.link == nil)

                Spacer()

                Button {
                    onRegenerate()
                } label: {
                    Image(systemName: "wand.and.stars")
                }
                .help("换一句")
            }
            .buttonStyle(.bordered)
        }
        .padding(10)
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.secondary.opacity(0.18), lineWidth: 1)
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
}
