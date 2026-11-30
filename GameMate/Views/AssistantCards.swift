import SwiftUI

/// 聊天里的行情卡：一行一只，红涨绿跌
struct StockCardView: View {
    let card: StockCard

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Space.s) {
                Text(card.title)
                    .font(.gmMeta.weight(.semibold))
                    .foregroundStyle(Theme.secondaryText)
                Spacer(minLength: 0)
                if let footnote = card.footnote {
                    Text(footnote)
                        .font(.system(.caption2))
                        .foregroundStyle(Theme.tertiaryText)
                        .monospacedDigit()
                }
            }
            .padding(.horizontal, Space.m)
            .padding(.top, Space.s + 2)
            .padding(.bottom, Space.xs)

            if let trend = card.trend, trend.count > 1 {
                sparkline(trend)
                    .padding(.horizontal, Space.m)
                    .padding(.bottom, Space.s)
            }

            ForEach(Array(card.rows.enumerated()), id: \.offset) { index, row in
                rowView(row)

                if index < card.rows.count - 1 {
                    Rectangle()
                        .fill(Theme.stroke.opacity(0.4))
                        .frame(height: 0.5)
                        .padding(.leading, Space.m)
                }
            }
        }
        .padding(.bottom, Space.xs)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func rowView(_ row: StockCardRow) -> some View {
        HStack(spacing: Space.s) {
            VStack(alignment: .leading, spacing: 1) {
                Text(row.name)
                    .font(.gmBody.weight(.medium))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)

                if let note = row.note {
                    Text(note)
                        .font(.system(.caption2))
                        .foregroundStyle(GainColor.of(row.noteChange))
                        .lineLimit(1)
                }
            }

            Spacer(minLength: Space.s)

            Text(row.price)
                .font(.gmBody.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(Theme.textPrimary)

            Text(row.percent)
                .font(.gmMeta.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(GainColor.of(row.change))
                .frame(width: 68, alignment: .trailing)
        }
        .padding(.horizontal, Space.m)
        .padding(.vertical, 7)
    }

    /// 收盘价序列压成一条线，涨红跌绿，平盘用次要色
    private func sparkline(_ values: [Double]) -> some View {
        let points = normalized(values)
        let change = (values.last ?? 0) - (values.first ?? 0)

        return GeometryReader { geometry in
            Path { path in
                for (index, value) in points.enumerated() {
                    let x = geometry.size.width * CGFloat(index) / CGFloat(max(points.count - 1, 1))
                    let y = geometry.size.height * (1 - value)
                    if index == 0 {
                        path.move(to: CGPoint(x: x, y: y))
                    } else {
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                }
            }
            .stroke(
                GainColor.of(change),
                style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)
            )
        }
        .frame(height: 36)
    }

    private func normalized(_ values: [Double]) -> [CGFloat] {
        guard let low = values.min(), let high = values.max(), high > low else {
            return values.map { _ in 0.5 }
        }
        return values.map { CGFloat(($0 - low) / (high - low)) }
    }
}

/// 聊天里的待办卡：能直接勾选完成，也能跳到足迹
struct TodoCardView: View {
    let card: TodoCard

    @Environment(TodoStore.self) private var todos
    @State private var router = AppRouter.shared

    private var linked: TodoItem? {
        guard let id = card.todoID else { return nil }
        return todos.items.first { $0.id == id }
    }

    private var isDone: Bool { linked?.isDone ?? (card.state == .completed) }

    var body: some View {
        HStack(spacing: Space.m) {
            Button(action: toggle) {
                Image(systemName: isDone ? "checkmark.circle.fill" : icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(isDone ? Theme.accentAlt : tint)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill((isDone ? Theme.accentAlt : tint).opacity(0.12)))
            }
            .buttonStyle(.plain)
            .disabled(linked == nil || card.state == .deleted)
            .accessibilityLabel(isDone ? "标记为未完成" : "标记为完成")

            VStack(alignment: .leading, spacing: 2) {
                Text(card.title)
                    .font(.gmBody.weight(.medium))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)

                if let detail = card.detail {
                    Text(detail)
                        .font(.gmMeta)
                        .foregroundStyle(Theme.tertiaryText)
                }
            }

            Spacer(minLength: 0)

            if linked != nil {
                Button {
                    router.tab = .notes
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.tertiaryText)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("在足迹中查看")
            }
        }
        .padding(Space.m)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func toggle() {
        guard let linked else { return }
        todos.toggle(linked)
    }

    private var icon: String {
        switch card.state {
        case .added: return "plus"
        case .completed: return "checkmark"
        case .rescheduled: return "clock.arrow.circlepath"
        case .deleted: return "trash"
        }
    }

    private var tint: Color {
        switch card.state {
        case .added: return Theme.accent
        case .completed: return Theme.accentAlt
        case .rescheduled: return .orange
        case .deleted: return .red
        }
    }
}

/// 聊天里的日记卡：写进足迹之后还能跳过去看
struct DiaryCardView: View {
    let card: DiaryCard

    @State private var router = AppRouter.shared

    var body: some View {
        HStack(spacing: Space.m) {
            Image(systemName: "book.closed.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.journal)
                .frame(width: 32, height: 32)
                .background(Circle().fill(Theme.journal.opacity(0.12)))

            VStack(alignment: .leading, spacing: 2) {
                Text(card.title.isEmpty ? "日记" : card.title)
                    .font(.gmBody.weight(.medium))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)

                if let detail = card.detail {
                    Text(detail)
                        .font(.gmMeta)
                        .foregroundStyle(Theme.tertiaryText)
                }
            }

            Spacer(minLength: 0)

            Button {
                router.tab = .notes
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.tertiaryText)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("在足迹中查看")
        }
        .padding(Space.m)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// 聊天里的天气卡：紧凑一行，跟随浅色/深色
struct WeatherCardView: View {
    let card: WeatherCard

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(spacing: Space.m) {
                Image(systemName: icon)
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 34)

                VStack(alignment: .leading, spacing: 2) {
                    Text(card.city)
                        .font(.gmMeta)
                        .foregroundStyle(Theme.secondaryText)

                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(card.temperature)°")
                            .font(.system(.title2, design: .rounded).weight(.bold))
                            .foregroundStyle(Theme.textPrimary)
                            .monospacedDigit()
                        Text(card.condition)
                            .font(.gmMeta)
                            .foregroundStyle(Theme.secondaryText)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: Space.s)

                VStack(alignment: .trailing, spacing: 2) {
                    Text("最高 \(card.high)°")
                    Text("最低 \(card.low)°")
                }
                .font(.gmMeta)
                .foregroundStyle(Theme.secondaryText)
                .monospacedDigit()
            }

            if hasDetails {
                Rectangle()
                    .fill(Theme.stroke.opacity(0.4))
                    .frame(height: 1)

                // 窄屏用竖排，避免 AQI 和风力挤在一起
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Space.s) {
                        airLabel
                        Spacer(minLength: Space.s)
                        windLabel
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        airLabel
                        windLabel
                    }
                }
                .font(.caption2)
            }
        }
        .padding(Space.m)
        .frame(maxWidth: 300, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Theme.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Theme.stroke.opacity(0.5), lineWidth: 1)
        )
    }

    private var hasDetails: Bool {
        card.aqi != nil || card.windForce != nil
    }

    @ViewBuilder
    private var airLabel: some View {
        if let aqi = card.aqi {
            let level = card.aqiLevel?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            Label(level.isEmpty ? "AQI \(aqi)" : "AQI \(aqi) \(level)", systemImage: "leaf.fill")
                .foregroundStyle(aqiColor(aqi))
                .lineLimit(1)
        }
    }

    @ViewBuilder
    private var windLabel: some View {
        if let force = card.windForce {
            Label(windText(force), systemImage: "wind")
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)
        }
    }

    private func windText(_ force: Int) -> String {
        [card.windDirection, "\(force)级"]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    private func aqiColor(_ aqi: Int) -> Color {
        switch aqi {
        case ..<51: return Theme.accentAlt
        case 51...100: return Color(red: 0.72, green: 0.62, blue: 0.16)
        case 101...150: return .orange
        case 151...200: return Color(red: 0.85, green: 0.35, blue: 0.20)
        default: return .red
        }
    }

    private var icon: String {
        let condition = card.condition
        if condition.contains("雷") { return "cloud.bolt.rain.fill" }
        if condition.contains("雪") { return "cloud.snow.fill" }
        if condition.contains("雨") { return "cloud.rain.fill" }
        if condition.contains("雾") || condition.contains("霾") { return "cloud.fog.fill" }
        if condition.contains("风") { return "wind" }
        if condition.contains("云") || condition.contains("阴") { return "cloud.fill" }
        return "sun.max.fill"
    }
}
