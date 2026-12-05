import SwiftUI
import UIKit

/// 保留系统 TabView 的外观，只旁听 Tab Bar 的点按：
/// 重复点击当前页签时通知页面滚回顶部。
struct TabBarReselectObserver: UIViewRepresentable {
    let onSelect: (Int) -> Void

    func makeUIView(context: Context) -> ObserverView {
        let view = ObserverView()
        view.onSelect = onSelect
        return view
    }

    func updateUIView(_ uiView: ObserverView, context: Context) {
        uiView.onSelect = onSelect
        uiView.attachIfNeeded()
    }

    final class ObserverView: UIView, UIGestureRecognizerDelegate {
        var onSelect: ((Int) -> Void)?

        private weak var tabBar: UITabBar?
        private var tap: UITapGestureRecognizer?

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
        }

        required init?(coder: NSCoder) {
            super.init(coder: coder)
            isUserInteractionEnabled = false
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            attachIfNeeded()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            attachIfNeeded()
        }

        func attachIfNeeded() {
            guard tabBar == nil, let controller = findTabBarController() else { return }
            let bar = controller.tabBar
            let gesture = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
            gesture.cancelsTouchesInView = false
            gesture.delegate = self
            bar.addGestureRecognizer(gesture)
            tabBar = bar
            tap = gesture
        }

        private func findTabBarController() -> UITabBarController? {
            var responder: UIResponder? = self
            while let current = responder {
                if let controller = current as? UITabBarController { return controller }
                responder = current.next
            }

            var view: UIView? = superview
            while let current = view {
                if let controller = current.next as? UITabBarController { return controller }
                view = current.superview
            }

            if let root = window?.rootViewController {
                return Self.findTabBarController(in: root)
            }
            return nil
        }

        private static func findTabBarController(in controller: UIViewController) -> UITabBarController? {
            if let tab = controller as? UITabBarController { return tab }
            for child in controller.children {
                if let tab = findTabBarController(in: child) { return tab }
            }
            if let presented = controller.presentedViewController {
                return findTabBarController(in: presented)
            }
            return nil
        }

        @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let bar = tabBar,
                  let items = bar.items,
                  !items.isEmpty,
                  bar.bounds.width > 0 else { return }

            let width = bar.bounds.width / CGFloat(items.count)
            guard width > 0 else { return }

            let point = gesture.location(in: bar)
            let index = min(max(Int(point.x / width), 0), items.count - 1)
            onSelect?(index)
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }
    }
}