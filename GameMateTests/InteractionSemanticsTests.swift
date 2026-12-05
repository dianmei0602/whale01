import XCTest
import CoreGraphics
@testable import GameMate

/// 第二阶段 UI 修复里可以静态验证的部分：对比度、动效 token、贴底判断、
/// 资讯卡翻译状态。真机布局/触控命中仍需 Xcode + 真机目视确认。
final class InteractionSemanticsTests: XCTestCase {

    // MARK: - 对比度

    func testAccentFillWithOnAccentMeetsWCAGAA() {
        XCTAssertGreaterThanOrEqual(
            GMColorTokens.accentFillLight.contrastRatio(with: GMColorTokens.onAccentLight),
            4.5,
            "浅色主按钮/选中 chip 上的文字必须达到 AA"
        )
        XCTAssertGreaterThanOrEqual(
            GMColorTokens.accentFillDark.contrastRatio(with: GMColorTokens.onAccentDark),
            4.5,
            "深色主按钮/选中 chip 上的文字必须达到 AA"
        )
        XCTAssertGreaterThanOrEqual(
            GMColorTokens.accentFillAltLight.contrastRatio(with: GMColorTokens.onAccentLight),
            4.5,
            "渐变起点也要达到 AA"
        )
        XCTAssertGreaterThanOrEqual(
            GMColorTokens.accentFillAltDark.contrastRatio(with: GMColorTokens.onAccentDark),
            4.5,
            "深色渐变起点也要达到 AA"
        )
    }

    func testAccentTextOnBackgroundsMeetsWCAGAA() {
        XCTAssertGreaterThanOrEqual(
            GMColorTokens.accentTextLight.contrastRatio(with: GMColorTokens.baseLight),
            4.5
        )
        XCTAssertGreaterThanOrEqual(
            GMColorTokens.accentTextDark.contrastRatio(with: GMColorTokens.baseDark),
            4.5
        )
    }

    func testInkOnBrightFillMeetsWCAGAA() {
        // SwipeRow 的完成/删除按钮用「红涨/绿跌」底色 + 墨色字
        let lightGreen = RGBTriplet(42, 174, 119)
        let darkGreen = RGBTriplet(67, 197, 138)
        let lightRed = RGBTriplet(240, 89, 90)
        let darkRed = RGBTriplet(255, 114, 114)
        for fill in [lightGreen, darkGreen, lightRed, darkRed] {
            XCTAssertGreaterThanOrEqual(
                fill.contrastRatio(with: GMColorTokens.inkOnBright),
                4.5
            )
        }
    }

    // MARK: - 动效

    func testReduceMotionDisablesAnimations() {
        XCTAssertNil(GMMotion.effective(GMMotion.standard, reduceMotion: true))
        XCTAssertNotNil(GMMotion.effective(GMMotion.standard, reduceMotion: false))
    }

    // MARK: - 股票操作

    func testStockAccessibilityLabelsStayStable() {
        XCTAssertEqual(StockSemantics.voiceSearch, "语音搜索股票")
        XCTAssertEqual(StockSemantics.removeWatch, "移出自选")
        XCTAssertEqual(StockSemantics.addWatch, "加入自选")
    }

    // MARK: - iOS 17 贴底判断

    func testNearBottomUsesThreshold() {
        // 内容比视口短：一定算在底部
        XCTAssertTrue(ScrollMetrics.isNearBottom(bottomY: 300, viewportHeight: 800))
        // 距底部 80pt，小于默认 120pt 阈值
        XCTAssertTrue(ScrollMetrics.isNearBottom(bottomY: 880, viewportHeight: 800))
        // 距底部 200pt：用户已经往上翻，不能自动拽回
        XCTAssertFalse(ScrollMetrics.isNearBottom(bottomY: 1_000, viewportHeight: 800))
        // 阈值边界：恰好 120 不算「在底部」
        XCTAssertFalse(ScrollMetrics.isNearBottom(bottomY: 920, viewportHeight: 800))
    }

    func testNearBottomRejectsUnstableLayout() {
        XCTAssertFalse(ScrollMetrics.isNearBottom(bottomY: .infinity, viewportHeight: 800))
        XCTAssertFalse(ScrollMetrics.isNearBottom(bottomY: 900, viewportHeight: 0))
    }

    func testNearBottomHysteresisPreventsBoundaryFlicker() {
        XCTAssertTrue(
            ScrollMetrics.nextNearBottom(currentlyNear: true, bottomY: 920, viewportHeight: 800)
        )
        XCTAssertFalse(
            ScrollMetrics.nextNearBottom(currentlyNear: true, bottomY: 970, viewportHeight: 800)
        )
        XCTAssertTrue(
            ScrollMetrics.nextNearBottom(currentlyNear: false, bottomY: 860, viewportHeight: 800)
        )
        XCTAssertTrue(
            ScrollMetrics.nextNearBottom(currentlyNear: false, bottomY: 790, viewportHeight: 800)
        )
    }

    func testBottomEdgeYSubtractsBottomSafeAreaOnly() {
        XCTAssertEqual(
            ScrollMetrics.bottomEdgeY(totalHeight: 800, safeAreaBottom: 100),
            700
        )
        XCTAssertEqual(
            ScrollMetrics.bottomEdgeY(totalHeight: 100, safeAreaBottom: 120),
            0
        )
        XCTAssertEqual(
            ScrollMetrics.bottomEdgeY(totalHeight: 0, safeAreaBottom: 0),
            0
        )
    }

    // MARK: - 资讯卡翻译状态

    func testTranslateActionStateMachine() {
        XCTAssertEqual(
            NewsCardSemantics.translateAction(
                showingTranslation: false, hasTranslation: false,
                isTranslating: false, didFail: false
            ),
            .translate
        )
        XCTAssertEqual(
            NewsCardSemantics.translateAction(
                showingTranslation: false, hasTranslation: true,
                isTranslating: false, didFail: false
            ),
            .showTranslation
        )
        XCTAssertEqual(
            NewsCardSemantics.translateAction(
                showingTranslation: true, hasTranslation: true,
                isTranslating: false, didFail: false
            ),
            .showOriginal
        )
        XCTAssertEqual(
            NewsCardSemantics.translateAction(
                showingTranslation: false, hasTranslation: false,
                isTranslating: false, didFail: true
            ),
            .retry
        )
        XCTAssertEqual(
            NewsCardSemantics.translateAction(
                showingTranslation: false, hasTranslation: false,
                isTranslating: true, didFail: false
            ),
            .unavailable
        )
    }

    func testDisplayedTitleFallsBackToOriginal() {
        XCTAssertEqual(
            NewsCardSemantics.displayedTitle(
                original: "Hello", translation: "你好", showingTranslation: true
            ),
            "你好"
        )
        XCTAssertEqual(
            NewsCardSemantics.displayedTitle(
                original: "Hello", translation: "  ", showingTranslation: true
            ),
            "Hello"
        )
        XCTAssertEqual(
            NewsCardSemantics.displayedTitle(
                original: "Hello", translation: "你好", showingTranslation: false
            ),
            "Hello"
        )
    }
}
