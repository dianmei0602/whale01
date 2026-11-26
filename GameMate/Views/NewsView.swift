import SwiftUI

struct NewsView: View {
    enum Mode: String, CaseIterable, Identifiable {
        case games = "游戏新闻"
        case ai = "AI Agent"

        var id: String { rawValue }
    }

    @Environment(SettingsStore.self) private var settings
    @Environment(\.openURL) private var openURL

    @State private var mode: Mode = .games
    @State private var games = NewsFeedViewModel(kind: .games)
    @State private var ai = NewsFeedViewModel(kind: .ai)
    @State private var keywordDraft = ""
    @State private var showKeywordEditor = false

    private var current: NewsFeedViewModel {
        mode == .games ? games : ai
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    Picker("栏目", selection: $mode) {
                        ForEach(Mode.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    if mode == .ai {
                        aiKeywordBar
                    }

                    content(for: current)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .background(AppBackground())
            .navigationTitle("资讯")
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                await current.load(keywords: settings.aiKeywords, force: true)
            }
            .task {
                await games.load()
            }
            .onChange(of: mode) { _, newMode in
                Task {
                    let vm = newMode == .games ? games : ai
                    await vm.load(keywords: settings.aiKeywords)
                }
            }
            .alert("AI 新闻关键词", isPresented: $showKeywordEditor) {
                TextField("例如 AI agent, MCP, agent skill", text: $keywordDraft)
                Button("取消", role: .cancel) {}
                Button("保存") {
                    settings.aiKeywords = keywordDraft
                    Task {
                        await ai.load(keywords: keywordDraft, force: true)
                    }
                }
            } message: {
                Text("会拿去搜索 Hacker News 的相关讨论")
            }
        }
    }

    private var aiKeywordBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11))
                .foregroundStyle(Theme.tertiaryText)
            Text(settings.aiKeywords)
                .font(.caption)
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)
            Spacer()
            Button("修改") {
                keywordDraft = settings.aiKeywords
                showKeywordEditor = true
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(Theme.accentAlt)
        }
        .card(padding: 12)
    }

    @ViewBuilder
    private func content(for vm: NewsFeedViewModel) -> some View {
        if vm.isLoading && vm.items.isEmpty {
            LoadingView()
                .card()
        } else if let error = vm.errorMessage, vm.items.isEmpty {
            ErrorCard(message: error) {
                Task {
                    await vm.load(keywords: settings.aiKeywords, force: true)
                }
            }
        } else {
            ForEach(vm.items) { item in
                newsRow(item)
            }
        }
    }

    private func newsRow(_ item: NewsItem) -> some View {
        Button {
            if let link = item.link {
                openURL(link)
            }
        } label: {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        TagPill(text: item.source, color: Theme.accentAlt)
                        Text(Format.relative(item.publishedAt))
                            .font(.caption2)
                            .foregroundStyle(Theme.tertiaryText)
                    }

                    Text(item.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.leading)
                        .lineLimit(3)

                    if !item.summary.isEmpty {
                        Text(item.summary)
                            .font(.caption)
                            .foregroundStyle(Theme.secondaryText)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)
                    }
                }

                Spacer(minLength: 0)

                if let imageURL = item.imageURL {
                    RemoteImage(url: imageURL, size: 76, corner: 10)
                }
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Theme.stroke, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}