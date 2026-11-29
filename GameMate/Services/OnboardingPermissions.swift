import Foundation
import Combine
import CoreLocation
import UserNotifications

/// 首次启动的授权引导：按顺序请求通知和定位，两个系统弹窗不会叠在一起。
@MainActor
final class OnboardingPermissions: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = OnboardingPermissions()

    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
    }

    func requestAll() async {
        let center = UNUserNotificationCenter.current()
        let settings = await withCheckedContinuation { continuation in
            center.getNotificationSettings { continuation.resume(returning: $0) }
        }
        if settings.authorizationStatus == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
        }

        // 等通知弹窗收起来再弹定位，否则第二个系统弹窗可能被吞掉
        try? await Task.sleep(nanoseconds: 400_000_000)
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
    }
}
