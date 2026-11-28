import SwiftUI

/// 删除后的短提示：几秒内点「撤销」把东西放回去
struct UndoBanner: View {
    let text: String
    let onUndo: () -> Void

    var body: some View {
        HStack(spacing: Space.m) {
            Text(text)
                .font(.footnote)
                .foregroundStyle(.white)
                .lineLimit(1)

            Spacer(minLength: Space.m)

            Button("撤销") {
                onUndo()
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.white)
        }
        .padding(.horizontal, Space.l)
        .padding(.vertical, 11)
        .background(Capsule().fill(Theme.textPrimary.opacity(0.92)))
        .padding(.horizontal, Space.l)
        .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
    }
}
