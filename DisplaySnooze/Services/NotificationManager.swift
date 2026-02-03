import Foundation
import UserNotifications

/// 通知管理器 - 处理系统通知
class NotificationManager: ObservableObject {
    static let shared = NotificationManager()

    @Published var notificationPermissionGranted: Bool = false

    private let center = UNUserNotificationCenter.current()
    private var configuration: AppConfiguration = AppConfiguration()

    private init() {
        setupNotificationCategories()
    }

    // MARK: - Public Methods

    func requestPermission() {
        center.requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] granted, error in
            DispatchQueue.main.async {
                self?.notificationPermissionGranted = granted
                if granted {
                    Logger.shared.info("通知权限已授予")
                } else {
                    Logger.shared.warning("通知权限被拒绝")
                }
            }
        }
    }

    func updateConfiguration(_ config: AppConfiguration) {
        self.configuration = config
    }

    // MARK: - Notification Types

    /// 发送即将熄灭通知
    func notifyAboutToSleep(screenName: String, remainingSeconds: Int) {
        guard configuration.showNotifications && configuration.notifyBeforeSleep else { return }

        let content = UNMutableNotificationContent()
        content.title = "屏幕即将熄灭"
        content.body = "\(screenName) 将在 \(remainingSeconds) 秒后熄灭"
        content.sound = .default
        content.categoryIdentifier = "SCREEN_SLEEP"
        content.userInfo = ["screenName": screenName]

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: trigger)

        center.add(request) { error in
            if let error = error {
                Logger.shared.error("发送即将熄灭通知失败: \(error.localizedDescription)")
            }
        }
    }

    /// 发送已熄灭通知
    func notifyScreenSleep(screenName: String) {
        guard configuration.showNotifications else { return }

        let content = UNMutableNotificationContent()
        content.title = "屏幕已熄灭"
        content.body = "\(screenName) 已进入休眠状态"
        content.sound = .default
        content.categoryIdentifier = "SCREEN_SLEEP"

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: trigger)

        center.add(request) { error in
            if let error = error {
                Logger.shared.error("发送已熄灭通知失败: \(error.localizedDescription)")
            }
        }
    }

    /// 发送配置变更通知
    func notifyConfigurationChanged(setting: String) {
        guard configuration.showNotifications else { return }

        let content = UNMutableNotificationContent()
        content.title = "配置已更新"
        content.body = "\(setting) 已更改"
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: trigger)

        center.add(request)
    }

    /// 发送错误通知
    func notifyError(message: String) {
        let content = UNMutableNotificationContent()
        content.title = "DisplaySnooze 错误"
        content.body = message
        content.sound = .default
        content.categoryIdentifier = "ERROR"

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: trigger)

        center.add(request) { error in
            if let error = error {
                Logger.shared.error("发送错误通知失败: \(error.localizedDescription)")
            }
        }
    }

    /// 发送权限缺失通知
    func notifyPermissionNeeded(permission: String) {
        let content = UNMutableNotificationContent()
        content.title = "需要权限"
        content.body = "DisplaySnooze 需要 \(permission) 权限才能正常工作"
        content.sound = .default
        content.categoryIdentifier = "PERMISSION_NEEDED"

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: trigger)

        center.add(request)
    }

    // MARK: - Private Methods

    private func setupNotificationCategories() {
        // 取消即将熄灭的操作
        let cancelAction = UNNotificationAction(
            identifier: "CANCEL_SLEEP",
            title: "保持唤醒",
            options: .foreground
        )

        // 立即唤醒操作
        let wakeAction = UNNotificationAction(
            identifier: "WAKE_SCREEN",
            title: "立即唤醒",
            options: .foreground
        )

        // 屏幕休眠类别
        let sleepCategory = UNNotificationCategory(
            identifier: "SCREEN_SLEEP",
            actions: [cancelAction, wakeAction],
            intentIdentifiers: [],
            options: []
        )

        // 错误类别
        let errorCategory = UNNotificationCategory(
            identifier: "ERROR",
            actions: [],
            intentIdentifiers: [],
            options: []
        )

        // 权限类别
        let permissionCategory = UNNotificationCategory(
            identifier: "PERMISSION_NEEDED",
            actions: [],
            intentIdentifiers: [],
            options: []
        )

        center.setNotificationCategories([sleepCategory, errorCategory, permissionCategory])
    }
}
