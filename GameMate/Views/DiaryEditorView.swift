import SwiftUI

struct DiaryEditorView: View {
    @Environment(DiaryStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var text: String
    @State private var recognizer = SpeechRecognizer()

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
                    Task {
                        if recognizer.isRecording {
                            recognizer.stop()
                        } else {
                            await recognizer.start()
                        }
                    }
                } label: {
                    HStack(spacing: Space.xs) {
                        Image(systemName: recognizer.isRecording ? "waveform" : "mic.fill")
                        Text(recognizer.isRecording ? "正在听… 点一下结束" : "语音输入")
                    }
                    .font(.gmSection)
                    .foregroundStyle(.white)
                    .padding(.horizontal, Space.m)
                    .padding(.vertical, Space.s)
                    .background(Capsule().fill(recognizer.isRecording ? Theme.accent : Theme.cardHigh))
                }
                .buttonStyle(.plain)

                if let error = recognizer.errorMessage {
                    Text(error)
                        .font(.gmMeta)
                        .foregroundStyle(.orange)
                }

                Spacer(minLength: 0)
            }
            .padding(Space.l)
            .background(AppBackground())
            .navigationTitle(isEditing ? "编辑日记" : "写日记")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        recognizer.stop()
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
            .onChange(of: recognizer.isRecording) { _, recording in
                guard !recording else { return }
                let spoken = recognizer.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !spoken.isEmpty else { return }
                text += (text.isEmpty ? "" : "\n") + spoken
                recognizer.transcript = ""
            }
        }
        .onDisappear {
            recognizer.stop()
        }
        .presentationDetents([.large])
    }

    private func save() {
        // 先收尾语音，避免在结束录音之前保存导致这段听写丢失
        if recognizer.isRecording || !recognizer.transcript.isEmpty {
            let spoken = recognizer.stop()
            if !spoken.isEmpty {
                text += (text.isEmpty ? "" : "\n") + spoken
            }
        }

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