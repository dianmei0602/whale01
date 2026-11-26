import SwiftUI

struct TodoEditorView: View {
    @Environment(TodoStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var title: String
    @State private var notes: String
    @State private var priority: TodoItem.Priority
    @State private var hasDueDate: Bool
    @State private var dueDate: Date
    @State private var isDone: Bool
    @State private var recognizer = SpeechRecognizer()

    private let original: TodoItem?

    init(item: TodoItem?) {
        let base = item ?? TodoItem()
        _title = State(initialValue: base.title)
        _notes = State(initialValue: base.notes)
        _priority = State(initialValue: base.priority)
        _hasDueDate = State(initialValue: base.dueDate != nil)
        _dueDate = State(initialValue: base.dueDate ?? Date())
        _isDone = State(initialValue: base.isDone)
        original = item
    }

    private var isEditing: Bool { original != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(alignment: .top, spacing: Space.s) {
                        TextField("要做什么？", text: $title, axis: .vertical)
                            .font(.body.weight(.medium))
                        Button {
                            Task {
                                if recognizer.isRecording {
                                    recognizer.stop()
                                } else {
                                    await recognizer.start()
                                }
                            }
                        } label: {
                            Image(systemName: recognizer.isRecording ? "waveform" : "mic.fill")
                                .foregroundStyle(recognizer.isRecording ? Theme.accent : Theme.tertiaryText)
                        }
                        .buttonStyle(.plain)
                    }

                    if let error = recognizer.errorMessage {
                        Text(error)
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    }
                }

                Section("备注") {
                    TextField("可选，多行也可以", text: $notes, axis: .vertical)
                        .lineLimit(2...6)
                }

                Section("时间") {
                    Toggle("设置截止时间", isOn: $hasDueDate)
                    if hasDueDate {
                        DatePicker("截止", selection: $dueDate, displayedComponents: [.date, .hourAndMinute])
                    }
                }

                Section("优先级") {
                    Picker("优先级", selection: $priority) {
                        ForEach(TodoItem.Priority.allCases) { level in
                            Text(level.label).tag(level)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                if isEditing {
                    Section {
                        Toggle("已完成", isOn: $isDone)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .navigationTitle(isEditing ? "编辑待办" : "新待办")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .fontWeight(.semibold)
                }
            }
        }
        .onChange(of: recognizer.isRecording) { _, recording in
            guard !recording else { return }
            let spoken = recognizer.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !spoken.isEmpty else { return }
            title += (title.isEmpty ? "" : " ") + spoken
            recognizer.transcript = ""
        }
        .onDisappear {
            // 保存或下滑关闭时也要停下来，否则麦克风和录音会话会在后台一直挂着
            recognizer.stop()
        }
        .presentationDetents([.large])
    }

    private func save() {
        // 先收尾语音：否则在点麦克风结束之前保存，这段听写会整个丢掉
        if recognizer.isRecording || !recognizer.transcript.isEmpty {
            let spoken = recognizer.stop()
            if !spoken.isEmpty {
                title += (title.isEmpty ? "" : " ") + spoken
            }
        }

        var item = original ?? TodoItem()
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        item.title = trimmed.isEmpty ? "未命名待办" : trimmed
        item.notes = notes
        item.priority = priority
        item.dueDate = hasDueDate ? dueDate : nil
        item.isDone = isDone
        if isEditing {
            item.completedAt = isDone ? (item.completedAt ?? Date()) : nil
            store.update(item)
        } else {
            store.add(item)
        }
        dismiss()
    }
}