import SwiftUI

/// 参考备忘录的列表：标题 + 摘要 + 日期，可搜索
struct DiarySectionView: View {
    @Environment(DiaryStore.self) private var store

    let onEdit: (DiaryEntry) -> Void

    @State private var query = ""

    private var allEntries: [DiaryEntry] { store.sorted }

    private var entries: [DiaryEntry] {
        guard !query.isEmpty else { return allEntries }
        return allEntries.filter { $0.text.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            if allEntries.isEmpty {
                EmptyStateView(
                    icon: "book.closed",
                    title: "还没有日记",
                    message: "点右上角的 + ，可以打字、说话，也可以插照片"
                )
                .card()
            } else {
                searchField

                if entries.isEmpty {
                    EmptyStateView(
                        icon: "magnifyingglass",
                        title: "没有匹配的日记",
                        message: "换个关键词试试"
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
                                        DiaryImageStore.delete(names: entry.images)
                                        store.remove(id: entry.id)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: Space.s) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.tertiaryText)
            TextField("搜索日记", text: $query)
                .font(.gmBody)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.tertiaryText)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, Space.m)
        .padding(.vertical, Space.s)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.cardHigh)
        )
    }

    private func row(_ entry: DiaryEntry) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                Text(entry.title.isEmpty ? "无标题" : entry.title)
                    .font(.gmBody.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text(shortDate(entry.date))
                    .font(.gmMeta)
                    .foregroundStyle(Theme.tertiaryText)
            }

            HStack(alignment: .top, spacing: 4) {
                if !entry.images.isEmpty {
                    Image(systemName: "photo")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.accentAlt)
                        .padding(.top, 2)
                }

                Text(preview(entry))
                    .font(.gmMeta)
                    .foregroundStyle(Theme.secondaryText)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func preview(_ entry: DiaryEntry) -> String {
        if !entry.bodyPreview.isEmpty { return entry.bodyPreview }
        return entry.images.isEmpty ? "没有正文" : "\(entry.images.count) 张图片"
    }

    private func shortDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        if Calendar.current.isDateInToday(date) {
            formatter.dateFormat = "HH:mm"
            return "今天 " + formatter.string(from: date)
        }
        if Calendar.current.isDateInYesterday(date) {
            return "昨天"
        }
        formatter.dateFormat = "M月d日"
        return formatter.string(from: date)
    }
}