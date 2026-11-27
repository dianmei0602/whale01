import SwiftUI

struct SectionHeader: View {
    let title: String
    var subtitle: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.gmSection)
                .foregroundStyle(Theme.textPrimary)
            if let subtitle {
                Text(subtitle)
                    .font(.gmMeta)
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
                .font(.gmSection)
                .foregroundStyle(.white)
                .padding(.horizontal, Space.l)
                .padding(.vertical, Space.s)
                .background(Capsule().fill(Theme.accent))
                .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Space.xl)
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
        HStack(spacing: Space.s) {
            ProgressView()
                .controlSize(.small)
                .tint(Theme.accentAlt)
            Text("加载中…")
                .font(.gmMeta)
                .foregroundStyle(Theme.tertiaryText)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Space.xl)
    }
}

struct ChipBar<Item: Hashable>: View {
    let items: [Item]
    let title: (Item) -> String
    @Binding var selection: Item

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Space.s) {
                ForEach(items, id: \.self) { item in
                    Button {
                        withAnimation(.snappy) {
                            selection = item
                        }
                    } label: {
                        Text(title(item))
                            .font(.gmSection)
                            .padding(.horizontal, Space.m)
                            .padding(.vertical, Space.s)
                            .background(
                                Capsule().fill(selection == item ? Theme.accent : Theme.cardHigh)
                            )
                            .foregroundStyle(selection == item ? Color.white : Theme.secondaryText)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 2)
        }
    }
}

struct GroupCard<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            content
        }
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Theme.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Theme.stroke.opacity(0.6), lineWidth: 1)
        )
    }
}

struct GroupRow<Content: View>: View {
    private let showDivider: Bool
    private let content: Content

    init(showDivider: Bool = true, @ViewBuilder content: () -> Content) {
        self.showDivider = showDivider
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            content
                .padding(.horizontal, Space.l)
                .padding(.vertical, Space.m)
                .frame(maxWidth: .infinity, alignment: .leading)
            if showDivider {
                Rectangle()
                    .fill(Theme.stroke)
                    .frame(height: 1)
                    .padding(.leading, Space.l)
            }
        }
    }
}

struct InlineMeta: View {
    let parts: [(String, Color)]

    var body: some View {
        HStack(spacing: Space.xs) {
            ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
                if index > 0 {
                    Text("·")
                        .foregroundStyle(Color.white.opacity(0.35))
                }
                Text(part.0)
                    .foregroundStyle(part.1)
            }
        }
        .font(.gmMeta)
        .lineLimit(1)
        .minimumScaleFactor(0.75)
    }
}