import SwiftUI

/// 页面头：34pt 大标题 + 13pt 副标题，右侧留给每个页面自己的动作
struct PageHeader<Trailing: View>: View {
    @ScaledMetric(relativeTo: .largeTitle) private var titleSize: CGFloat = 28
    let title: String
    var subtitle: String?
    /// 右侧图标前的一行小字，比如「3 待办 · 12 日记」
    var detail: String?
    /// 聊天页那种紧凑标题，其余页面用大标题
    var compact: Bool
    let trailing: Trailing

    init(
        title: String,
        subtitle: String? = nil,
        detail: String? = nil,
        compact: Bool = false,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.title = title
        self.subtitle = subtitle
        self.detail = detail
        self.compact = compact
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .center, spacing: Space.s) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(compact ? .system(.title2).weight(.bold) : .system(size: titleSize, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                if let subtitle {
                    Text(subtitle)
                        .font(.gmMeta)
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: Space.s)

            if let detail {
                Text(detail)
                    .font(.gmMeta)
                    .foregroundStyle(Theme.tertiaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            HStack(spacing: Space.s) {
                trailing
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, Space.xs)
    }
}

extension PageHeader where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil, detail: String? = nil, compact: Bool = false) {
        self.init(title: title, subtitle: subtitle, detail: detail, compact: compact) { EmptyView() }
    }
}

/// 区块外壳：标题 + 右侧说明或动作 + 内容
struct SectionBox<Content: View>: View {
    private let title: String
    private let note: String?
    private let actionTitle: String?
    private let action: (() -> Void)?
    private let content: Content

    init(
        _ title: String,
        note: String? = nil,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.note = note
        self.actionTitle = actionTitle
        self.action = action
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                Text(title)
                    .font(.gmSection)
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: 0)
                if let note {
                    Text(note)
                        .font(.gmMeta)
                        .foregroundStyle(Theme.tertiaryText)
                }
                if let actionTitle, let action {
                    Button(actionTitle, action: action)
                        .font(.gmMeta.weight(.medium))
                        .foregroundStyle(Theme.accent)
                        .buttonStyle(.plain)
                }
            }
            content
        }
    }
}

struct SegmentedBar<Item: Hashable>: View {
    let items: [Item]
    let title: (Item) -> String
    @Binding var selection: Item
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 4) {
            ForEach(items, id: \.self) { item in
                Button {
                    GMMotion.run(GMMotion.snappy, reduceMotion: reduceMotion) {
                        selection = item
                    }
                } label: {
                    Text(title(item))
                        .font(.gmSection)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                        .background {
                            if selection == item {
                                Color.clear
                                    .softControl(in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                            }
                        }
                        .foregroundStyle(selection == item ? Theme.textPrimary : Theme.secondaryText)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background {
            Color.clear
                .softInset(in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        }
    }
}

/// 中国市场习惯：红涨绿跌
enum GainColor {
    static let up = GlassSoft.dataUp
    static let down = GlassSoft.dataDown

    static func of(_ value: Double) -> Color {
        if value > 0 { return up }
        if value < 0 { return down }
        return Theme.secondaryText
    }
}
