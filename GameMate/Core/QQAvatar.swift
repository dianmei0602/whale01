import SwiftUI

/// 2003 年前后那种像素小头像：16×16 的色块脸，纯代码画，不依赖图片资源
struct QQAvatar: View {
    enum Kind {
        case assistant
        case user
    }

    let kind: Kind
    var size: CGFloat = 42

    private static let grid = 16

    var body: some View {
        ZStack {
            background

            Canvas { context, canvasSize in
                let cell = canvasSize.width / CGFloat(Self.grid)
                for (rowIndex, row) in rows.enumerated() {
                    for (columnIndex, character) in row.enumerated() {
                        guard let color = palette[character] else { continue }
                        let rect = CGRect(
                            x: CGFloat(columnIndex) * cell,
                            y: CGFloat(rowIndex) * cell,
                            width: cell + 0.6,
                            height: cell + 0.6
                        )
                        context.fill(Path(rect), with: .color(color))
                    }
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.18, style: .continuous)
                .strokeBorder(Color.black.opacity(0.28), lineWidth: 1)
        )
    }

    private var background: some View {
        switch kind {
        case .assistant:
            return Color(red: 0.13, green: 0.42, blue: 0.78)
        case .user:
            return Color(red: 0.93, green: 0.55, blue: 0.30)
        }
    }

    private var palette: [Character: Color] {
        switch kind {
        case .assistant:
            return [
                "1": Color(red: 0.05, green: 0.11, blue: 0.20),
                "2": Color(red: 0.18, green: 0.45, blue: 0.79),
                "3": Color(red: 0.85, green: 0.93, blue: 1.00),
                "4": Color(red: 0.07, green: 0.16, blue: 0.25),
                "5": Color(red: 1.00, green: 0.79, blue: 0.24)
            ]
        case .user:
            return [
                "1": Color(red: 0.23, green: 0.14, blue: 0.09),
                "2": Color(red: 0.42, green: 0.27, blue: 0.14),
                "3": Color(red: 1.00, green: 0.85, blue: 0.72),
                "4": Color(red: 0.16, green: 0.10, blue: 0.07),
                "5": Color(red: 0.77, green: 0.33, blue: 0.25)
            ]
        }
    }

    private var rows: [String] {
        switch kind {
        case .assistant:
            return [
                "0000000500000000",
                "0000000100000000",
                "0000111111100000",
                "0011222222211000",
                "0112222222222110",
                "0122222222222210",
                "1222222222222221",
                "1233333333333321",
                "1233333333333321",
                "1234443344433321",
                "1234443344433321",
                "1233333333333321",
                "1233355555333321",
                "0123333333333210",
                "0012333333332100",
                "0000111111110000"
            ]
        case .user:
            return [
                "0000000000000000",
                "0001111111100000",
                "0011222222211000",
                "0112222222222110",
                "0122222222222210",
                "1222222222222221",
                "1233333333333321",
                "1233333333333321",
                "1233443333443321",
                "1233443333443321",
                "1233333333333321",
                "1233355555333321",
                "0123333333333210",
                "0012333333332100",
                "0001233333321000",
                "0000111111110000"
            ]
        }
    }
}