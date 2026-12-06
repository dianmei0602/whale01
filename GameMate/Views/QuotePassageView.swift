import SwiftUI

/// 醍醐灌顶：首页使用「每日一读」暖色精简卡片（参考极简人文风），点开后看完整原文、注音、白话译文与朗读；
/// 文库页默认展开完整模式。
struct QuotePassageView: View {
    let passage: DailyPassage
    var compactCard: Bool = false
    var onSwap: (() -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    @State private var translation: String?
    @State private var translating = false
    @State private var failed = false
    @State private var speaker = SpeechSpeaker()
    @State private var showReader = false

    private var amberTint: Color {
        colorScheme == .dark
            ? Color(red: 0.96, green: 0.69, blue: 0.25)
            : Color(red: 0.71, green: 0.33, blue: 0.04)
    }

    private var cardBackground: Color {
        colorScheme == .dark
            ? Color(red: 0.145, green: 0.133, blue: 0.114)
            : Color(red: 0.984, green: 0.969, blue: 0.933)
    }

    private var cardBorder: Color {
        colorScheme == .dark
            ? Color(red: 0.96, green: 0.76, blue: 0.42).opacity(0.20)
            : Color(red: 0.925, green: 0.882, blue: 0.792)
    }

    private var estimatedMinutes: Int {
        max(1, min(8, Int(ceil(Double(passage.text.count) / 220.0))))
    }

    var body: some View {
        Group {
            if compactCard {
                compactBody
            } else {
                fullPassageCard
            }
        }
        .sheet(isPresented: $showReader) {
            NavigationStack {
                ScrollView {
                    fullPassageCard
                        .padding(Space.l)
                }
                .background(AppBackground())
                .navigationTitle(passage.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("完成") { showReader = false }
                    }
                }
            }
        }
        .task(id: passage.text) {
            translation = QuoteTranslation.cached(passage.text)
            failed = false
        }
        .onChange(of: passage.text) { _, _ in
            speaker.stop()
        }
        .onDisappear {
            speaker.stop()
        }
    }

    private var compactBody: some View {
        Button {
            showReader = true
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: Space.s) {
                    Label("醍醐灌顶 · 每日一读", systemImage: "book")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(amberTint)

                    Spacer(minLength: 0)

                    if let onSwap {
                        Button {
                            onSwap()
                        } label: {
                            Text("换一篇")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(amberTint)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(amberTint.opacity(0.12)))
                        }
                        .buttonStyle(.plain)
                    }
                }

                Text(passage.title)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text(passage.text)
                    .font(.system(size: 14))
                    .lineSpacing(4)
                    .foregroundStyle(Theme.secondaryText)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                HStack {
                    Text("\(passage.author) · \(estimatedMinutes) 分钟阅读")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.tertiaryText)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Text("阅读全文 →")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(amberTint)
                }
                .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: GlassSoft.rCard, style: .continuous)
                    .fill(cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: GlassSoft.rCard, style: .continuous)
                    .strokeBorder(cardBorder, lineWidth: 1)
            )
            .shadow(color: Theme.cardShadow, radius: 6, x: 0, y: 2)
        }
        .buttonStyle(PressableCardStyle())
    }

    private var fullPassageCard: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .top, spacing: Space.xs) {
                Text("「")
                    .font(.system(size: 34, weight: .bold, design: .serif))
                    .foregroundStyle(amberTint.opacity(0.35))
                    .offset(y: 3)

                Text(passage.text)
                    .font(.system(.body, design: .serif))
                    .lineSpacing(7)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }

            let notes = PinyinAnnotator.annotation(for: passage.text, limit: 10)
            if !notes.isEmpty {
                Text("注音　\(notes)")
                    .font(.caption2)
                    .foregroundStyle(Theme.tertiaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            translationBlock

            HStack(spacing: Space.s) {
                Text(passage.source)
                    .font(.gmBody)
                    .foregroundStyle(Theme.secondaryText)

                Spacer(minLength: 0)

                Button {
                    if speaker.isPreparing {
                        speaker.stop()
                    } else if speaker.isPaused {
                        speaker.resume()
                    } else if speaker.isSpeaking {
                        speaker.pause()
                    } else {
                        speaker.speak(passage.text)
                    }
                } label: {
                    HStack(spacing: 4) {
                        if speaker.isPreparing {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(Theme.accent)
                        } else {
                            Image(systemName: speaker.isPaused ? "play.fill"
                                  : (speaker.isSpeaking ? "pause.fill" : "speaker.wave.2.fill"))
                        }
                        Text(speaker.isPreparing ? "准备中"
                             : (speaker.isPaused ? "继续" : (speaker.isSpeaking ? "暂停" : "朗读")))
                    }
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Theme.accent.opacity(0.10)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(speaker.isPreparing ? "取消准备"
                                     : (speaker.isPaused ? "继续朗读"
                                        : (speaker.isSpeaking ? "暂停朗读" : "朗读这段摘抄")))

                Text("经典")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(amberTint)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(amberTint.opacity(0.12)))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(tint: amberTint)
    }

    @ViewBuilder
    private var translationBlock: some View {
        if translating {
            HStack(spacing: 6) {
                ProgressView().controlSize(.mini)
                Text("正在译成白话…")
                    .font(.caption2)
                    .foregroundStyle(Theme.tertiaryText)
            }
            .padding(.top, 2)
        } else if let translation {
            HStack(alignment: .top, spacing: 6) {
                Text("白话")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Theme.accentAlt)
                    .padding(.top, 2)

                Text(translation)
                    .font(.gmBody)
                    .foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            .padding(.top, 2)
        } else if failed {
            Button("重试白话译文") {
                Task { await loadTranslation() }
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(Theme.accent)
        } else if QuoteTranslation.hasKey {
            Button("看白话译文") {
                Task { await loadTranslation() }
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(Theme.accent)
        } else {
            Text("配置 DeepSeek Key 后可看白话译文")
                .font(.caption2)
                .foregroundStyle(Theme.tertiaryText)
        }
    }

    private func loadTranslation() async {
        guard !translating else { return }
        translating = true
        failed = false
        do {
            translation = try await QuoteTranslation.translate(passage.text)
        } catch {
            failed = true
        }
        translating = false
    }
}
