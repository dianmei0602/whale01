import Foundation
import SwiftUI

enum StoryThread: String, CaseIterable, Identifiable, Hashable {
    case frontier = "边患线"
    case finance = "财政线"
    case faction = "党争线"

    var id: String { rawValue }
    var shortTitle: String {
        switch self {
        case .frontier: "边患"
        case .finance: "财政"
        case .faction: "党争"
        }
    }
    var color: Color {
        switch self {
        case .frontier: DamingTheme.frontier
        case .finance: DamingTheme.finance
        case .faction: DamingTheme.faction
        }
    }
}

struct EpisodePoster: View {
    let episode: NarrativeEpisode

    private var places: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for place in episode.scenes.flatMap({ $0.events.map(\.place) }) where !place.isEmpty {
            if seen.insert(place).inserted {
                result.append(place)
            }
            if result.count == 5 { break }
        }
        return result
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Canvas { context, size in
                let points = routePoints(in: size)
                var path = Path()
                for (index, point) in points.enumerated() {
                    if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
                context.stroke(path, with: .color(DamingTheme.accent), lineWidth: 2.5)
                for (index, point) in points.enumerated() {
                    let rect = CGRect(x: point.x - 4, y: point.y - 4, width: 8, height: 8)
                    context.fill(Path(ellipseIn: rect), with: .color(index == 0 ? DamingTheme.accent : DamingTheme.secondary))
                }
            }
            .padding(.top, 44)

            VStack(alignment: .leading, spacing: 8) {
                Text(episode.years)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(DamingTheme.accent)
                Text(episode.title)
                    .font(.system(size: 32, weight: .bold, design: .serif))
                    .foregroundStyle(DamingTheme.primaryText)
                Text(episode.question)
                    .font(.system(size: 14, design: .serif))
                    .foregroundStyle(DamingTheme.secondary)
                    .lineLimit(3)
            }
            .padding(18)

            VStack {
                HStack {
                    Text("第\(episode.act)幕")
                        .font(.caption)
                        .foregroundStyle(DamingTheme.secondary)
                    Spacer()
                    Text(String(format: "EP.%02d", episode.no))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(DamingTheme.secondary)
                }
                Spacer()
            }
            .padding(18)
        }
        .frame(height: 430)
        .background(DamingTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(episode.title)，\(episode.years)，行动路线示意图")
    }

    private func routePoints(in size: CGSize) -> [CGPoint] {
        let count = max(1, min(5, places.count))
        return (0..<count).map { index in
            let x = 40 + (size.width - 80) * CGFloat(index) / CGFloat(max(1, count - 1))
            let y = size.height * 0.46 + sin(CGFloat(index + episode.no) * 1.15) * 44 + CGFloat(index) * 10
            return CGPoint(x: x, y: y)
        }
    }
}

struct MetricStrip: View {
    let values: [(String, String)]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(values.enumerated()), id: \.offset) { entry in
                VStack(spacing: 3) {
                    Text(entry.element.0)
                        .font(.system(size: 22, weight: .semibold, design: .serif).monospacedDigit())
                        .foregroundStyle(DamingTheme.accent)
                    Text(entry.element.1)
                        .font(.caption)
                        .foregroundStyle(DamingTheme.faint)
                }
                .frame(maxWidth: .infinity)
                if entry.offset < values.count - 1 {
                    Rectangle().fill(DamingTheme.ground).frame(width: 2, height: 44)
                }
            }
        }
        .padding(.vertical, 13)
        .background(DamingTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct EpisodeThreadChart: View {
    let scenes: [NarrativeScene]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { geometry in
                Canvas { context, size in
                    let left: CGFloat = 16
                    let right: CGFloat = 16
                    let top: CGFloat = 14
                    let chartHeight: CGFloat = 118
                    let denominator = max(1, scenes.count - 1)
                    for thread in StoryThread.allCases {
                        var path = Path()
                        for (index, scene) in scenes.enumerated() {
                            let score = Double(scene.threadIntensity[thread.rawValue]?.score ?? 0) / 100
                            let x = left + CGFloat(index) / CGFloat(denominator) * (size.width - left - right)
                            let y = top + (1 - score) * chartHeight
                            if index == 0 { path.move(to: CGPoint(x: x, y: y)) }
                            else { path.addLine(to: CGPoint(x: x, y: y)) }
                        }
                        context.stroke(path, with: .color(thread.color), style: StrokeStyle(lineWidth: thread == .frontier ? 2.5 : 1.5, dash: thread == .finance ? [5, 4] : thread == .faction ? [2, 4] : []))
                    }
                    var baseline = Path()
                    baseline.move(to: CGPoint(x: left, y: top + chartHeight + 18))
                    baseline.addLine(to: CGPoint(x: size.width - right, y: top + chartHeight + 18))
                    context.stroke(baseline, with: .color(DamingTheme.separator), lineWidth: 1)
                }
            }
            .frame(height: 158)
            .accessibilityElement()
            .accessibilityLabel("本集边患、财政、党争三线行动图")

            HStack {
                ThreadLegend()
                Spacer()
                Text("场1—\(scenes.count)")
                    .font(.caption)
                    .foregroundStyle(DamingTheme.faint)
            }
        }
        .padding(14)
        .background(DamingTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct ThreadLegend: View {
    var body: some View {
        HStack(spacing: 12) {
            ForEach(StoryThread.allCases) { thread in
                HStack(spacing: 5) {
                    Capsule().fill(thread.color).frame(width: 14, height: 2)
                    Text(thread.shortTitle)
                        .font(.caption)
                        .foregroundStyle(DamingTheme.faint)
                }
            }
        }
    }
}

struct PhaseBadge: View {
    let phase: StoryPhase

    var body: some View {
        Text(phase.rawValue)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(phase == .reversal || phase == .cost ? DamingTheme.accent : DamingTheme.secondary)
    }
}
