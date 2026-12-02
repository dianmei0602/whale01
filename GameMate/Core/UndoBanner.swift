import SwiftUI

/// 删除后的短提示：几秒内点「撤销」把东西放回去
struct UndoBanner: View {
    let text: String
    let onUndo: () -> Void

    var body: some View {
        HStack(spacing: Space.m) {
            Text(text)
                .font(.footnote)
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)

            Spacer(minLength: Space.m)

            Button("撤销") {
                onUndo()
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.accent)
        }
        .padding(.horizontal, Space.l)
        .padding(.vertical, 11)
        .background(Color.clear.softCapsule())
        .padding(.horizontal, Space.l)
    }
}
