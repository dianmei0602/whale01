import SwiftUI

/// 聊天「贴底判断」的纯计算部分。
///
/// iOS 17 没有 iOS 18 才提供的滚动几何回调，所以这里不依赖那套 API：
/// 在列表底部放一个零高锚点，用 GeometryReader 读取它在命名坐标系里的位置，
/// 再和视口高度比较。
enum ScrollMetrics {
    /// - Parameters:
    ///   - bottomY: 底部锚点相对 ScrollView 顶部的最大 Y（已含滚动偏移）
    ///   - viewportHeight: ScrollView 可视高度
    ///   - threshold: 距离底部多少点以内算「贴着底部」
    static func isNearBottom(
        bottomY: CGFloat,
        viewportHeight: CGFloat,
        threshold: CGFloat = 120
    ) -> Bool {
        guard bottomY.isFinite, viewportHeight > 0, threshold >= 0 else {
            // 布局还没稳定或锚点被 LazyVStack 回收时，保守地认为不在底部，
            // 避免用户正在翻历史却被新消息拽回最下面。
            return false
        }
        return bottomY - viewportHeight < threshold
    }

    /// 滚动容器「可视底边」的 Y。GeometryReader 在 safeAreaInset 下仍可能拿到
    /// 整屏高度，而底部锚点在贴底时的 Y 就是 `总高 - 底部安全区`；顶部安全区
    /// 已经包含在内容坐标里，不能再减一次，否则大标题 + 状态栏会把阈值吃掉。
    static func bottomEdgeY(totalHeight: CGFloat, safeAreaBottom: CGFloat) -> CGFloat {
        guard totalHeight.isFinite, totalHeight > 0 else { return 0 }
        return max(0, totalHeight - max(0, safeAreaBottom))
    }
}

/// 底部锚点直接上报 Bool，只在「跨过阈值」时触发一次状态更新，
/// 不会让滚动过程中每一帧都重算整个聊天页。
struct ScrollNearBottomKey: PreferenceKey {
    static var defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = nextValue()
    }
}

/// 放进聊天列表最底部（`id("bottom")` 的同一个视图上）即可工作。
/// 使用方需要给 ScrollView 设置同名的 `.coordinateSpace(name:)`。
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
                    Color.clear.preference(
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
