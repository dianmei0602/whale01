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
            .foregroundStyle(Theme.accentText)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.xs)
        .background(Color.clear.softCapsule())
        .padding(.horizontal, Space.l)
    }
}
