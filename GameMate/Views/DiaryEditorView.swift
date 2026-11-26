import SwiftUI

struct DiaryEditorView: View {
    @Environment(DiaryStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var text: String
    @State private var showVoice = false

    private let original: DiaryEntry?

    init(entry: DiaryEntry?) {
        _text = State(initialValue: entry?.text ?? "")
        original = entry
    }

    private var isEditing: Bool { original != nil }

    private var trimmedText: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Space.m) {
                ZStack(alignment: .topLeading) {
                    TextEditor(text: $text)
                        .scrollContentBackground(.hidden)
                        .font(.gmBody)
                        .padding(Space.s)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Theme.card)
                        )

                    if text.isEmpty {
                        Text("今天发生了什么？可以点下面的麦克风说")
                            .font(.gmBody)
                            .foregroundStyle(Theme.tertiaryText)
                            .padding(.horizontal, Space.m)
                            .padding(.vertical, Space.m + 2)
                            .allowsHitTesting(false)
                    }
                }

                Button {
                    showVoice = true
                } label: {
                    HStack(spacing: Space.xs) {
                        Image(systemName: "mic.fill")
                        Text("语音输入")
                    }
                    .font(.gmSection)
                    .foregroundStyle(Theme.textPrimary)
                    .padding(.horizontal, Space.m)
                    .padding(.vertical, Space.s)
                    .background(Capsule().fill(Theme.cardHigh))
                }
                .buttonStyle(.plain)

                Spacer(minLength: 0)
            }
            .padding(Space.l)
            .background(AppBackground())
            .navigationTitle(isEditing ? "编辑日记" : "写日记")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        save()
                    }
                    .fontWeight(.semibold)
                    .disabled(trimmedText.isEmpty)
                }
            }
        }
        .sheet(isPresented: $showVoice) {
            VoiceInputSheet(hint: "说说今天发生了什么，说完自动写进日记") { spoken in
                text += (text.isEmpty ? "" : "\n") + spoken
            }
        }
        .presentationDetents([.large])
    }

    private func save() {
        var entry = original ?? DiaryEntry()
        entry.text = trimmedText
        if isEditing {
            store.update(entry)
        } else {
            entry.date = Date()
            store.add(entry)
        }
        dismiss()
    }
}