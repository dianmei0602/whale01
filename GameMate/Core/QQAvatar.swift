import SwiftUI

/// 早期 QQ 那种方块头像：纯手绘，不依赖图片资源
struct QQAvatar: View {
    enum Kind {
        case assistant
        case user
    }

    let kind: Kind
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
                .fill(background)

            face
                .frame(width: size, height: size)
        }
        .frame(width: size, height: size)
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
                .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
    }

    private var background: LinearGradient {
        switch kind {
        case .assistant:
            return LinearGradient(
                colors: [Color(red: 0.36, green: 0.72, blue: 1.0), Color(red: 0.16, green: 0.47, blue: 0.92)],
                startPoint: .top,
                endPoint: .bottom
            )
        case .user:
            return LinearGradient(
                colors: [Color(red: 1.0, green: 0.72, blue: 0.35), Color(red: 0.95, green: 0.45, blue: 0.25)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    /// 简笔脸：头发/帽子 + 眼睛 + 嘴
    private var face: some View {
        ZStack {
            // 头
            Circle()
                .fill(Color(red: 1.0, green: 0.90, blue: 0.80))
                .frame(width: size * 0.58, height: size * 0.58)
                .offset(y: size * 0.06)

            // 上头那一撮，模拟老 QQ 头像的造型
            hair
                .frame(width: size * 0.62, height: size * 0.32)
                .offset(y: -size * 0.20)

            // 眼睛
            HStack(spacing: size * 0.14) {
                eye
                eye
            }
            .offset(y: size * 0.02)

            // 嘴
            Path { path in
                path.addArc(
                    center: CGPoint(x: size * 0.5, y: size * 0.60),
                    radius: size * 0.09,
                    startAngle: .degrees(20),
                    endAngle: .degrees(160),
                    clockwise: false
                )
            }
            .stroke(Color(red: 0.35, green: 0.22, blue: 0.16), style: StrokeStyle(lineWidth: max(1.2, size * 0.045), lineCap: .round))
            .frame(width: size, height: size)
        }
    }

    private var hair: some View {
        ZStack {
            Ellipse()
                .fill(Color(red: 0.20, green: 0.17, blue: 0.16))
            if kind == .assistant {
                // 天线，省得两个头像撞脸
                Rectangle()
                    .fill(Color.white.opacity(0.9))
                    .frame(width: max(1.5, size * 0.05), height: size * 0.18)
                    .offset(y: -size * 0.20)
                Circle()
                    .fill(Color(red: 1.0, green: 0.86, blue: 0.30))
                    .frame(width: size * 0.12, height: size * 0.12)
                    .offset(y: -size * 0.29)
            }
        }
    }

    private var eye: some View {
        Circle()
            .fill(Color(red: 0.16, green: 0.13, blue: 0.12))
            .frame(width: max(2, size * 0.09), height: max(2, size * 0.09))
    }
}