import SwiftUI
import UIKit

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

    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .task(id: url) {
            guard let url else {
                image = nil
                return
            }
            image = await ImageLoading.thumbnail(
                url: url,
                maxPixel: Int(size * UIScreen.main.scale)
            )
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

    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                placeholder
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .task(id: url) {
            guard let url else {
                image = nil
                return
            }
            image = await ImageLoading.thumbnail(
                url: url,
                maxPixel: 900
            )
        }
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
                .foregroundStyle(Theme.warning)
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
        case 1: return Theme.journal
        case 2: return Theme.slate
        case 3: return Theme.coral
        default: return Theme.tertiaryText
        }
    }

    var body: some View {
        Text("\(rank)")
            .font(.system(.subheadline, design: .rounded).weight(.bold))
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
    @Environment(\.colorScheme) private var scheme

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
                            .foregroundStyle(selection == item ? Color.white : GlassSoft.text2Color(scheme))
                            .padding(.horizontal, Space.m)
                            .padding(.vertical, Space.s)
                            .background {
                                if selection == item {
                                    Capsule().fill(LinearGradient(
                                        colors: [Theme.accentAlt, Theme.accent],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ))
                                } else {
                                    Color.clear.glassPill()
                                }
                            }
                    }
                    .buttonStyle(PressableCardStyle())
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
        .glassCard(corner: 18, padding: 0)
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
                    .fill(GlassSoft.hair)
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
