import SwiftUI

struct SectionHeader: View {
    let title: String
    var subtitle: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
            if let subtitle {
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(Theme.tertiaryText)
            }
            Spacer(minLength: 0)
        }
    }
}

struct TagPill: View {
    let text: String
    var color: Color = Theme.accent

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(color.opacity(0.16)))
    }
}

struct RemoteImage: View {
    let url: URL?
    var size: CGFloat = 60
    var corner: CGFloat = 12

    var body: some View {
        content
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
    }

    @ViewBuilder
    private var content: some View {
        if let url {
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFill()
                } else if phase.error != nil {
                    placeholder
                } else {
                    placeholder
                }
            }
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        ZStack {
            Theme.cardHigh
            Image(systemName: "photo")
                .font(.system(size: size * 0.28))
                .foregroundStyle(Theme.tertiaryText)
        }
    }
}

struct RemoteWideImage: View {
    let url: URL?
    var height: CGFloat = 92
    var aspect: CGFloat = 460.0 / 215.0

    var body: some View {
        Group {
            if let url {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        placeholder
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var placeholder: some View {
        ZStack {
            Theme.cardHigh
            Image(systemName: "gamecontroller.fill")
                .font(.system(size: height * 0.3))
                .foregroundStyle(Theme.tertiaryText)
        }
    }
}

struct ErrorCard: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "wifi.exclamationmark")
                .font(.title2)
                .foregroundStyle(.orange)
            Text(message)
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
            Button("重试", action: retry)
                .font(.footnote.weight(.semibold))
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .card()
    }
}

struct EmptyStateView: View {
    let icon: String
    let title: String
    var message: String? = nil

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 34))
                .foregroundStyle(Theme.tertiaryText)
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.secondaryText)
            if let message {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(Theme.tertiaryText)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
    }
}

struct RankBadge: View {
    let rank: Int

    private var tint: Color {
        switch rank {
        case 1: return Color(red: 1.0, green: 0.78, blue: 0.25)
        case 2: return Color(red: 0.78, green: 0.82, blue: 0.88)
        case 3: return Color(red: 0.85, green: 0.56, blue: 0.32)
        default: return Theme.tertiaryText
        }
    }

    var body: some View {
        Text("\(rank)")
            .font(.system(size: 15, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(tint)
            .frame(width: 26, alignment: .leading)
    }
}

struct LoadingView: View {
    var body: some View {
        HStack(spacing: 8) {
            ProgressView()
                .controlSize(.small)
                .tint(Theme.accentAlt)
            Text("加载中…")
                .font(.caption)
                .foregroundStyle(Theme.tertiaryText)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
    }
}