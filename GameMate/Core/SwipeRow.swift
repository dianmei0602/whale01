import SwiftUI

/// 左滑露出「完成 / 删除」的行容器。ScrollView 里没有原生 swipeActions，只能自己来。
struct SwipeRow<Content: View>: View {
    let onComplete: () -> Void
    let onDelete: () -> Void
    private let content: Content

    @State private var offset: CGFloat = 0

    private let actionWidth: CGFloat = 76

    init(
        onComplete: @escaping () -> Void,
        onDelete: @escaping () -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.onComplete = onComplete
        self.onDelete = onDelete
        self.content = content()
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            HStack(spacing: 0) {
                action(title: "完成", icon: "checkmark", color: GainColor.down) {
                    close()
                    onComplete()
                }
                action(title: "删除", icon: "trash", color: GainColor.up) {
                    close()
                    onDelete()
                }
            }
            .frame(width: actionWidth * 2)
            .opacity(offset < -4 ? 1 : 0)

            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(GlassSoft.glassFill)
                .offset(x: offset)
                .gesture(dragGesture)
                .onTapGesture { close() }
        }
        .clipped()
    }

    private func action(title: String, icon: String, color: Color, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                Text(title)
                    .font(.system(.caption))
            }
            .foregroundStyle(.white)
            .frame(width: actionWidth)
            .frame(maxHeight: .infinity)
            .background(color)
        }
        .buttonStyle(.plain)
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 14)
            .onChanged { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                offset = max(-actionWidth * 2, min(0, value.translation.width))
            }
            .onEnded { value in
                let shouldOpen = value.translation.width < -actionWidth / 2
                withAnimation(.snappy) {
                    offset = shouldOpen ? -actionWidth * 2 : 0
                }
            }
    }

    private func close() {
        guard offset != 0 else { return }
        withAnimation(.snappy) { offset = 0 }
    }
}
