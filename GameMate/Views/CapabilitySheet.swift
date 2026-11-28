import SwiftUI

struct Capability: Identifiable {
    let id = UUID()
    let title: String
    let symbol: String
    let tint: Color
    /// 点了之后直接发给助手的话
    let prompt: String
}

/// 输入框左边那个「+」打开的能力面板：点一个就等于替用户问一句
struct CapabilitySheet: View {
    let onPick: (String) -> Void

    @Environment(\.dismiss) private var dismiss

    private let items: [Capability] = [
        Capability(title: "天气", symbol: "cloud.sun.fill", tint: Color(red: 0.29, green: 0.56, blue: 0.85),
                   prompt: "今天天气怎么样？"),
        Capability(title: "行情", symbol: "chart.line.uptrend.xyaxis", tint: Color(red: 0.85, green: 0.33, blue: 0.31),
                   prompt: "大盘现在怎么样？"),
        Capability(title: "资讯", symbol: "newspaper.fill", tint: Color(red: 0.09, green: 0.60, blue: 0.57),
                   prompt: "有什么值得看的游戏资讯？"),
        Capability(title: "榜单", symbol: "crown.fill", tint: Color(red: 0.88, green: 0.63, blue: 0.19),
                   prompt: "App Store 畅销榜现在前面是什么？"),
        Capability(title: "待办", symbol: "checklist", tint: Color(red: 0.48, green: 0.42, blue: 0.85),
                   prompt: "我今天还有什么没做完的？"),
        Capability(title: "日记", symbol: "book.closed.fill", tint: Color(red: 0.35, green: 0.56, blue: 0.35),
                   prompt: "回顾一下我这周的日记"),
        Capability(title: "音乐", symbol: "music.note", tint: Color(red: 0.56, green: 0.56, blue: 0.58),
                   prompt: "现在在放什么歌？"),
        Capability(title: "联网", symbol: "magnifyingglass", tint: Color(red: 0.24, green: 0.43, blue: 0.62),
                   prompt: "最近有什么值得关注的科技新闻？")
    ]

    private let columns = Array(repeating: GridItem(.flexible(), spacing: Space.m), count: 4)

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            Text("让它做什么")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Theme.textPrimary)

            LazyVGrid(columns: columns, spacing: Space.l) {
                ForEach(items) { item in
                    Button {
                        onPick(item.prompt)
                        dismiss()
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: item.symbol)
                                .font(.system(size: 22, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 58, height: 58)
                                .background(
                                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                                        .fill(item.tint)
                                )

                            Text(item.title)
                                .font(.system(size: 11))
                                .foregroundStyle(Theme.textPrimary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, Space.l)
        .padding(.top, Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .presentationDetents([.height(320)])
        .presentationDragIndicator(.visible)
    }
}
