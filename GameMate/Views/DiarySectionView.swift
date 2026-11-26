import SwiftUI

struct DiarySectionView: View {
    @Environment(DiaryStore.self) private var store

    let onEdit: (DiaryEntry) -> Void

    private var entries: [DiaryEntry] { store.sorted }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            if entries.isEmpty {
                EmptyStateView(
                    icon: "book.closed",
                    title: "还没有日记",
                    message: "点右上角的 + ，可以打字也可以直接说"
                )
                .card()
            } else {
                GroupCard {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                        GroupRow(showDivider: index < entries.count - 1) {
                            Button {
                                onEdit(entry)
                            } label: {
                                row(entry)
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button("编辑") { onEdit(entry) }
                                Button("删除", role: .destructive) {
                                    store.remove(id: entry.id)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func row(_ entry: DiaryEntry) -> some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(dateText(entry.date))
                .font(.gmMeta)
                .foregroundStyle(Theme.accentAlt)
            Text(entry.text)
                .font(.gmBody)
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.leading)
                .lineLimit(4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func dateText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        if Calendar.current.isDateInToday(date) {
            formatter.dateFormat = "今天 HH:mm"
        } else if Calendar.current.isDateInYesterday(date) {
            formatter.dateFormat = "昨天 HH:mm"
        } else {
            formatter.dateFormat = "M月d日 EEEE HH:mm"
        }
        return formatter.string(from: date)
    }
}