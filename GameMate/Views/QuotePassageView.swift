import SwiftUI

/// 醍醐灌顶：一整篇经典，附生僻字注音；白话译文需要手动点开
struct QuotePassageView: View {
    let passage: DailyPassage

    @State private var translation: String?
    @State private var translating = false
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .top, spacing: Space.xs) {
                Text("「")
                    .font(.system(size: 34, weight: .bold, design: .serif))
                    .foregroundStyle(Theme.accent.opacity(0.28))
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

                Text("经典")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.accentAlt)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Theme.accentAlt.opacity(0.12)))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .task(id: passage.text) {
            translation = QuoteTranslation.cached(passage.text)
            failed = false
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
