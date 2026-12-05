import SwiftUI
import UIKit

struct AssistantComposer: View {
    @Binding var input: String
    @Binding var inputFocused: Bool
    @Binding var inputHeight: CGFloat

    let hasKey: Bool
    let isThinking: Bool
    let canSend: Bool
    let pendingAction: AssistantViewModel.PendingAction?
    let errorMessage: String?
    let onConfirmPending: (Bool) -> Void
    let onStop: () -> Void
    let onSubmit: () -> Void
    let onVoiceTap: () -> Void
    let onVoiceLongPress: () -> Void
    let onOpenCapabilities: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            if let pendingAction {
                AssistantPendingCard(
                    prompt: pendingAction.prompt,
                    onCancel: { onConfirmPending(false) },
                    onAllow: { onConfirmPending(true) }
                )
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.gmMeta)
                    .foregroundStyle(Theme.warning)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Space.s)
                    .padding(.top, Space.s)
            }

            Rectangle()
                .fill(Theme.stroke)
                .frame(height: 1)

            HStack(alignment: .bottom, spacing: Space.s) {
                HStack(alignment: .bottom, spacing: 2) {
                    Image(systemName: "waveform")
                        .font(.system(size: 27, weight: .semibold))
                        .foregroundStyle(hasKey ? Theme.accent : Theme.tertiaryText)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                        .onTapGesture {
                            guard hasKey else { return }
                            onVoiceTap()
                        }
                        .onLongPressGesture(minimumDuration: 0.55) {
                            guard hasKey else { return }
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            onVoiceLongPress()
                        }
                        .accessibilityAddTraits(.isButton)
                        .accessibilityLabel("语音输入，长按实时对话")
                        .padding(.leading, 4)
                        .padding(.bottom, 4)

                    ZStack(alignment: .topLeading) {
                        if input.isEmpty {
                            Text("说点什么…")
                                .font(.gmBody)
                                .foregroundStyle(
                                    hasKey ? Theme.tertiaryText : Theme.tertiaryText.opacity(0.6)
                                )
                                .padding(.top, 8)
                                .allowsHitTesting(false)
                        }

                        GrowingTextView(
                            text: $input,
                            isFocused: $inputFocused,
                            height: $inputHeight,
                            isEditable: hasKey,
                            onSubmit: onSubmit
                        )
                        .frame(height: inputHeight)
                    }
                    .padding(.leading, Space.m)
                }
                .background {
                    Color.clear
                        .softInset(in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }

                // 有文字时右侧是发送；空输入时才露出「+」打开能力面板
                if isThinking {
                    InputIconButton(systemName: "stop.fill") {
                        onStop()
                    }
                } else if canSend {
                    InputIconButton(systemName: "arrow.up", filled: true) {
                        onSubmit()
                    }
                    .accessibilityLabel("发送")
                } else {
                    InputIconButton(systemName: "plus", isEnabled: hasKey) {
                        onOpenCapabilities()
                    }
                }
            }
            .padding(.horizontal, Space.l)
            .padding(.vertical, Space.s)
        }
        .background(.ultraThinMaterial)
    }
}
