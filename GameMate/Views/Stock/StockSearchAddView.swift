import SwiftUI

struct StockSearchAddView: View {
    @Environment(StockStore.self) private var store

    let onAdded: () -> Void

    @State private var draft = ""
    @State private var hits: [StockService.SearchHit] = []
    @State private var isSearching = false
    @State private var addError: String?
    @State private var showVoice = false
    @FocusState private var inputFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(spacing: Space.s) {
                HeaderIconButton(systemName: "waveform", iconSize: 26) {
                    showVoice = true
                }
                .accessibilityLabel(StockSemantics.voiceSearch)

                TextField("搜名字或代码", text: $draft)
                    .font(.gmBody)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .submitLabel(.search)
                    .focused($inputFocused)
                    .onSubmit {
                        inputFocused = false
                        Task { await performLookup() }
                    }
                    .padding(.horizontal, Space.m)
                    .padding(.vertical, Space.s)
                    .background {
                        Color.clear
                            .softInset(in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                Button {
                    Task { await performLookup() }
                } label: {
                    Group {
                        if isSearching {
                            ProgressView().controlSize(.small)
                        } else {
                            Text("添加")
                                .font(.gmSection)
                        }
                    }
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 62, height: 44)
                    .background(Capsule().fill(Theme.accentFill))
                }
                .buttonStyle(.plain)
                .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty || isSearching)
            }

            if let addError {
                Text(addError)
                    .font(.gmMeta)
                    .foregroundStyle(Theme.warning)
            }

            if !hits.isEmpty {
                GroupCard {
                    ForEach(Array(hits.enumerated()), id: \.element.id) { index, hit in
                        GroupRow(showDivider: index < hits.count - 1) {
                            Button {
                                finishAdd(hit.code)
                            } label: {
                                HStack(spacing: Space.s) {
                                    Image(systemName: "plus.circle.fill")
                                        .foregroundStyle(Theme.accent)
                                    Text(hit.name)
                                        .font(.gmBody.weight(.medium))
                                        .foregroundStyle(Theme.textPrimary)
                                    Text(hit.code.uppercased())
                                        .font(.gmMeta)
                                        .foregroundStyle(Theme.tertiaryText)
                                    Spacer(minLength: 0)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .task(id: draft) {
            await searchAfterPause()
        }
        .sheet(isPresented: $showVoice) {
            // 说完把话填进搜索框，命中一只就直接加进自选
            VoiceInputSheet(hint: "说出股票名称或代码，比如「贵州茅台」") { spoken in
                draft = spoken
                Task { await performLookup() }
            }
        }
    }

    /// 边打边搜：输入停顿 300ms 再发请求，避免每敲一个字都查一次
    private func searchAfterPause() async {
        let query = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            hits = []
            addError = nil
            return
        }
        guard query.contains(where: { !$0.isNumber }) else {
            hits = []
            return
        }
        addError = nil
        try? await Task.sleep(nanoseconds: 300_000_000)
        guard !Task.isCancelled else { return }

        isSearching = true
        defer { isSearching = false }
        do {
            let found = try await StockService.search(query)
            guard !Task.isCancelled else { return }
            hits = found
            if found.isEmpty {
                addError = "没搜到「\(query)」，换个名字试试"
            }
        } catch {
            guard !Task.isCancelled else { return }
            addError = FriendlyError.text(error)
        }
    }

    /// 纯数字直接加；有汉字就去搜索，让用户点一下
    private func performLookup() async {
        addError = nil
        let input = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else { return }

        if input.allSatisfy({ $0.isNumber }) {
            if let code = StockService.normalize(input) {
                finishAdd(code)
            } else {
                addError = StockError.badCode.errorDescription
            }
            return
        }

        // 列表已经出来了就让用户自己点，只有一个候选才替他们加
        if hits.count == 1 {
            finishAdd(hits[0].code)
            return
        }
        if !hits.isEmpty {
            inputFocused = false
            return
        }

        isSearching = true
        defer { isSearching = false }
        let found = (try? await StockService.search(input)) ?? []
        if found.isEmpty {
            addError = "没搜到「\(input)」，换个名字试试"
        } else if found.count == 1 {
            finishAdd(found[0].code)
        } else {
            hits = found
            inputFocused = false
        }
    }

    private func finishAdd(_ code: String) {
        if let message = store.add(code) {
            addError = message
        } else {
            inputFocused = false
            draft = ""
            hits = []
            onAdded()
        }
    }
}
