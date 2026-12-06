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
    let onDictationTap: () -> Void
    let onOpenCapabilities: () -> Void
    var onQuickPrompt: ((String) -> Void)? = nil

    private static let quickPrompts: [(title: String, prompt: String)] = [
        ("总结今日安排", "帮我总结一下今天的待办、日程和天气安排"),
        ("今天天气", "查一下今天和明天的天气，顺便给个穿衣建议"),
        ("看自选股", "看看我自选股今天的最新行情和涨跌"),
        ("聊今日一读", "结合今天「醍醐灌顶」的每日一读，和我聊聊它的启发"),
        ("设早间提醒", "帮我设一个明天早上 8:30 的提醒，提醒我查看今日安排"),
        ("今日热榜", "帮我看看今天游戏、AI 科技和全网最值得关注的热点")
    ]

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

            if hasKey, !isThinking, let onQuickPrompt {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Space.s) {
                        ForEach(Self.quickPrompts, id: \.title) { item in
                            Button {
                                onQuickPrompt(item.prompt)
                            } label: {
                                Text(item.title)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundStyle(Theme.secondaryText)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(
                                        Capsule()
                                            .fill(Theme.cardHigh)
                                            .overlay(Capsule().strokeBorder(Theme.stroke, lineWidth: 1))
                                    )
                            }
                            .buttonStyle(PressableCardStyle())
                        }
                    }
                    .padding(.horizontal, Space.l)
                    .padding(.vertical, 7)
                }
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
                        .accessibilityAddTraits(.isButton)
                        .accessibilityLabel("开启火山实时语音对话")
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
                    .padding(.trailing, 40)
                    .overlay(alignment: .bottomTrailing) {
                        Button(action: onDictationTap) {
                            Image(systemName: "mic.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(hasKey ? Theme.accent : Theme.tertiaryText)
                                .frame(width: 36, height: 36)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .disabled(!hasKey)
                        .padding(.trailing, 4)
                        .padding(.bottom, 2)
                        .accessibilityLabel("火山语音转文字")
                    }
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
