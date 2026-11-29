import SwiftUI
import UIKit

/// 日记保存后的只读预览：像一页排版好的日记，不再直接进编辑框。
struct DiaryPreviewView: View {
    @Environment(DiaryStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private let entryID: UUID
    private let initial: DiaryEntry
    @State private var editing = false

    init(entry: DiaryEntry) {
        entryID = entry.id
        initial = entry
    }

    private var entry: DiaryEntry {
        store.entries.first { $0.id == entryID } ?? initial
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.l) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(entry.title.isEmpty ? "无题" : entry.title)
                            .font(.system(.title, design: .serif).weight(.semibold))
                            .foregroundStyle(Theme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(dateLine)
                            .font(.gmMeta)
                            .foregroundStyle(Theme.tertiaryText)
                    }

                    Rectangle()
                        .fill(Theme.stroke.opacity(0.45))
                        .frame(height: 1)

                    if !bodyText.isEmpty {
                        Text(bodyText)
                            .font(.system(.body, design: .serif))
                            .lineSpacing(7)
                            .foregroundStyle(Theme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                    }

                    if !entry.images.isEmpty {
                        imageGrid
                    }

                    Text("\(bodyText.count) 字")
                        .font(.caption2)
                        .foregroundStyle(Theme.tertiaryText)
                }
                .padding(Space.l)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Theme.card)
                )
                .padding(Space.l)
            }
            .scrollIndicators(.hidden)
            .background(AppBackground())
            .navigationTitle("日记预览")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("编辑") { editing = true }
                }
            }
            .sheet(isPresented: $editing) {
                DiaryEditorView(entry: entry)
            }
        }
        .presentationDetents([.large])
    }

    private var bodyText: String {
        let lines = entry.text.components(separatedBy: .newlines)
        guard let titleIndex = lines.firstIndex(where: {
            !$0.trimmingCharacters(in: .whitespaces).isEmpty
        }) else {
            return ""
        }
        return lines
            .dropFirst(titleIndex + 1)
            .joined(separator: "\n")
            .trimmingCharacters(in: .newlines)
    }

    private var dateLine: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日 HH:mm"
        return formatter.string(from: entry.date)
    }

    private var imageGrid: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 120), spacing: Space.s)],
            spacing: Space.s
        ) {
            ForEach(entry.images, id: \.self) { name in
                if let image = UIImage(contentsOfFile: DiaryImageStore.url(for: name).path) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(minHeight: 140)
                        .frame(maxWidth: .infinity)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
        .padding(.top, Space.xs)
    }
}
