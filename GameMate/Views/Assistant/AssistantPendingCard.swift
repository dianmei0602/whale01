import SwiftUI

struct AssistantPendingCard: View {
    let prompt: String
    let onCancel: () -> Void
    let onAllow: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .top, spacing: Space.s) {
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 2)

                Text(prompt)
                    .font(.gmBody)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: Space.s) {
                Spacer(minLength: 0)

                Button("取消", action: onCancel)
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                Button("允许", action: onAllow)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .tint(Theme.accent)
            }
        }
        .padding(Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(corner: 14, padding: 0)
        .padding(.horizontal, Space.s)
        .padding(.top, Space.s)
    }
}
