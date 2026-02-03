import Foundation
import Cocoa
import Combine

/// 权限状态
struct PermissionStatus: Equatable {
    let accessibility: PermissionState
    let notifications: PermissionState

    enum PermissionState: Equatable {
        case granted
        case denied
        case notDetermined
    }

    var isComplete: Bool {
        accessibility == .granted
    }
}

/// 权限管理器 - 检查和引导用户授予必要的权限
class PermissionManager: ObservableObject {
    static let shared = PermissionManager()

    @Published var permissionStatus: PermissionStatus
    private var refreshTimer: Timer?
    private var onPermissionGranted: (() -> Void)?
    private var lastAccessibilityCheck: Date = Date.distantPast
    private var cachedAccessibilityState: PermissionStatus.PermissionState = .denied

    private init() {
        // 初始状态假设未授权，等待实际检查
        self.permissionStatus = PermissionStatus(accessibility: .notDetermined, notifications: .notDetermined)
        startAutoRefresh()
    }

    deinit {
        stopAutoRefresh()
    }

    // MARK: - Public Methods

    /// 设置权限授予后的回调
    func setPermissionGrantedCallback(_ callback: @escaping () -> Void) {
        self.onPermissionGranted = callback
    }

    /// 刷新权限状态
    func refreshPermissions() {
        let oldStatus = permissionStatus
        let newAccessibility = checkAccessibilityPermission()

        permissionStatus = PermissionStatus(
            accessibility: newAccessibility,
            notifications: .notDetermined
        )

        // 如果权限从未授予变为授予，触发回调
        if oldStatus.accessibility != .granted && permissionStatus.accessibility == .granted {
            Logger.shared.info("权限已授予，触发回调")
            onPermissionGranted?()
        }
    }

    /// 启动自动刷新（每1秒检查一次权限状态）
    private func startAutoRefresh() {
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.refreshPermissions()
        }
    }

    private func stopAutoRefresh() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    /// 检查辅助功能权限
    /// 使用系统 API + 检查 ActivityDetector 实际状态
    func checkAccessibilityPermission() -> PermissionStatus.PermissionState {
        // 方法1：检查 ActivityDetector 是否已经在监听
        let isActuallyMonitoring = ActivityDetector.shared.isMonitoring()

        if isActuallyMonitoring {
            // 如果已经在监听，说明肯定有权限
            cachedAccessibilityState = .granted
            Logger.shared.debug("辅助功能权限已授予（监听器运行中）")
            return .granted
        }

        // 方法2：系统 API 检查（每5秒检查一次）
        let now = Date()
        let shouldCheckSystem = now.timeIntervalSince(lastAccessibilityCheck) > 5.0

        if shouldCheckSystem {
            let systemTrusted = AXIsProcessTrusted()
            lastAccessibilityCheck = now
            Logger.shared.debug("系统API检查辅助功能权限: \(systemTrusted ? "已授予" : "未授予")")

            if systemTrusted {
                cachedAccessibilityState = .granted
                return .granted
            }
        }

        // 使用缓存的结果
        cachedAccessibilityState = .denied
        Logger.shared.debug("辅助功能权限未授予")
        return .denied
    }

    /// 通过尝试创建事件 tap 来实际验证权限
    /// 注意：当已有事件 tap 在运行时，此方法可能不准确
    private func verifyByCreatingEventTap() -> Bool {
        // 如果 ActivityDetector 已经在监听，直接返回 true
        if ActivityDetector.shared.isMonitoring() {
            return true
        }

        let eventMask = (1 << CGEventType.mouseMoved.rawValue)

        // 尝试创建一个简单的事件 tap
        let testTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(eventMask),
            callback: { _, _, event, _ in
                return Unmanaged.passUnretained(event)
            },
            userInfo: nil
        )

        let hasPermission = testTap != nil

        // 如果创建了测试 tap，立即清理
        if let testTap = testTap {
            let runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, testTap, 0)
            if let runLoopSource = runLoopSource {
                CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
            }
            CGEvent.tapEnable(tap: testTap, enable: false)
            // 立即清理
            if let runLoopSource = runLoopSource {
                CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
            }
        }

        return hasPermission
    }

    /// 检查通知权限
    static func checkNotificationPermission() -> PermissionStatus.PermissionState {
        return .notDetermined
    }

    /// 检查所有权限
    static func checkPermissions() -> PermissionStatus {
        let accessibility = shared.checkAccessibilityPermission()
        let notifications = checkNotificationPermission()

        return PermissionStatus(
            accessibility: accessibility,
            notifications: notifications
        )
    }

    /// 打开系统设置的辅助功能页面
    func openAccessibilitySettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!

        let workspace = NSWorkspace.shared
        if workspace.open(url) {
            Logger.shared.info("已打开辅助功能设置页面")
        } else {
            // 备用方案：使用 AppleScript 打开系统设置
            let script = """
            tell application "System Preferences"
                activate
                set current pane to pane id "com.apple.preference.security"
                reveal anchor "Privacy_Accessibility" of pane id "com.apple.preference.security"
            end tell
            """

            if let appleScript = NSAppleScript(source: script) {
                var error: NSDictionary?
                appleScript.executeAndReturnError(&error)
            }
        }
    }

    /// 打开系统设置的通用页面
    func openNotificationsSettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.notifications")!

        NSWorkspace.shared.open(url)
        Logger.shared.info("已打开通知设置页面")
    }

    /// 请求辅助功能权限（显示系统提示）
    func requestAccessibilityPermission() {
        // 触发系统提示
        let options: [String: Any] = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]

        if let cfOptions = options as CFDictionary? {
            _ = AXIsProcessTrustedWithOptions(cfOptions)
        }

        Logger.shared.info("已请求辅助功能权限")
    }
}
