import SwiftUI

/// 聊天「贴底判断」的纯计算部分。
enum ScrollMetrics {
    static func isNearBottom(
        bottomY: CGFloat,
        viewportHeight: CGFloat,
        threshold: CGFloat = 120
    ) -> Bool {
        guard bottomY.isFinite, viewportHeight > 0, threshold >= 0 else {
            return false
        }
        return bottomY - viewportHeight < threshold
    }

    /// 带滞后带的贴底状态机：避免在边界附近或回弹拖拽时高频闪烁。
    static func nextNearBottom(
        currentlyNear: Bool,
        bottomY: CGFloat,
        viewportHeight: CGFloat,
        enterThreshold: CGFloat = 80,
        exitThreshold: CGFloat = 160
    ) -> Bool {
        let threshold = currentlyNear ? exitThreshold : enterThreshold
        return isNearBottom(
            bottomY: bottomY,
            viewportHeight: viewportHeight,
            threshold: threshold
        )
    }

    static func bottomEdgeY(totalHeight: CGFloat, safeAreaBottom: CGFloat) -> CGFloat {
        guard totalHeight.isFinite, totalHeight > 0 else { return 0 }
        return max(0, totalHeight - max(0, safeAreaBottom))
    }
}

struct ScrollBottomYKey: PreferenceKey {
    static var defaultValue: CGFloat = .infinity

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

struct ScrollNearBottomKey: PreferenceKey {
    static var defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = nextValue()
    }
}

struct ScrollBottomAnchor: View {
    let coordinateSpace: String
    var bottomEdgeY: CGFloat
    var threshold: CGFloat = 120

    var body: some View {
        Color.clear
            .frame(height: 0)
            .background {
                GeometryReader { proxy in
                    let bottomY = proxy.frame(in: .named(coordinateSpace)).maxY
                    Color.clear
                        .preference(key: ScrollBottomYKey.self, value: bottomY)
                        .preference(
                            key: ScrollNearBottomKey.self,
                            value: ScrollMetrics.isNearBottom(
                                bottomY: bottomY,
                                viewportHeight: bottomEdgeY,
                                threshold: threshold
                            )
                        )
                }
            }
            .allowsHitTesting(false)
    }
}
