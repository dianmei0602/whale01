import SwiftUI

/// 醍醐灌顶的一段：古文原文 + 生僻字注音 + 白话译文
struct QuotePassageView: View {
    let quotes: [DailyQuote]

    @State private var translation: String?
    @State private var translating = false
    @State private var failed = false

    private var text: String {
        quotes.map(\.text).joined()
    }

    private var source: String {
        quotes.first?.source ?? ""
    }

    private var category: DailyQuote.Category {
        quotes.first?.category ?? .classics
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .top, spacing: Space.xs) {
                Text("「")
                    .font(.system(size: 38, weight: .bold, design: .serif))
                    .foregroundStyle(Theme.accent.opacity(0.3))
                    .offset(y: 4)

                Text(text)
                    .font(.system(.title3, design: .serif).weight(.medium))
                    .lineSpacing(8)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }

            let notes = PinyinAnnotator.annotation(for: text)
            if !notes.isEmpty {
                Text("注音　\(notes)")
                    .font(.caption2)
                    .foregroundStyle(Theme.tertiaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            translationBlock

            HStack(spacing: Space.s) {
                Text(source)
                    .font(.gmBody)
                    .foregroundStyle(Theme.secondaryText)

                Spacer(minLength: 0)

                Text(category.rawValue)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.accentAlt)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Theme.accentAlt.opacity(0.12)))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .task(id: text) {
            translation = QuoteTranslation.cached(text)
            failed = false
            if translation == nil, QuoteTranslation.hasKey {
                await loadTranslation(auto: true)
            }
        }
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
            }
            .padding(.top, 2)
        } else if failed {
            Button("重试白话译文") {
                Task { await loadTranslation(auto: false) }
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(Theme.accent)
        } else if QuoteTranslation.hasKey {
            Button("看白话译文") {
                Task { await loadTranslation(auto: false) }
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(Theme.accent)
        }
    }

    private func loadTranslation(auto: Bool) async {
        guard !translating else { return }
        translating = true
        failed = false
        do {
            translation = try await QuoteTranslation.translate(text)
        } catch {
            failed = true
        }
        translating = false
    }
}
