import Foundation
import Cocoa
import CoreGraphics

/// 活动检测服务 - 监听鼠标和键盘事件
class ActivityDetector: ObservableObject {
    static let shared = ActivityDetector()

    @Published var lastActivityTime: Date = Date()
    @Published var lastActiveScreenId: String?
    @Published var currentMouseScreenId: String?

    // 每个屏幕的最后活动时间
    @Published var screenActivityTimes: [String: Date] = [:]

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var screenMap: [String: NSScreen] = [:]
    private var configuration: AppConfiguration = AppConfiguration()

    // 权限检查定时器
    private var permissionCheckTimer: Timer?
    private var isMonitoringActive = false

    // 输入活动回调 - 用于检测到输入时通知其他模块
    var onInputActivity: (() -> Void)?

    private init() {
        buildScreenMap()
    }

    // MARK: - Public Methods

    func startMonitoring() {
        guard !isMonitoringActive else {
            Logger.shared.info("事件监听器已在运行")
            return
        }

        Logger.shared.info("开始监听输入事件")
        buildScreenMap()

        let eventMask = (1 << CGEventType.mouseMoved.rawValue) |
                       (1 << CGEventType.leftMouseDragged.rawValue) |
                       (1 << CGEventType.rightMouseDragged.rawValue) |
                       (1 << CGEventType.keyDown.rawValue) |
                       (1 << CGEventType.flagsChanged.rawValue)

        let callback: CGEventTapCallBack = { (proxy, type, event, refcon) in
            guard let refcon = refcon else {
                return Unmanaged.passUnretained(event)
            }

            let detector = Unmanaged<ActivityDetector>.fromOpaque(refcon).takeUnretainedValue()
            detector.handleEvent(type, event: event)

            return Unmanaged.passUnretained(event)
        }

        let userData = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())

        Logger.shared.info("准备创建事件监听器...")
        eventTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(eventMask),
            callback: callback,
            userInfo: userData
        )

        if let eventTap = eventTap {
            Logger.shared.info("事件监听器创建成功，正在添加到运行循环...")
            runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, eventTap, 0)
            if let runLoopSource = runLoopSource {
                Logger.shared.info("运行循环源创建成功，正在添加到主运行循环...")
                // 使用主运行循环确保事件能正确分发
                CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
                CGEvent.tapEnable(tap: eventTap, enable: true)
                isMonitoringActive = true
                Logger.shared.info("事件监听器已启动")

                // 启动权限检查定时器
                startPermissionCheckTimer()
            } else {
                Logger.shared.error("无法创建运行循环源")
                isMonitoringActive = false
            }
        } else {
            Logger.shared.error("无法创建事件监听器 - 请授予辅助功能权限")
            isMonitoringActive = false
            // 启动定时检查，等待权限授予
            startPermissionCheckTimer()
        }
    }

    func stopMonitoring() {
        isMonitoringActive = false
        stopPermissionCheckTimer()

        if let eventTap = eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
        }
        if let runLoopSource = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        Logger.shared.info("停止监听输入事件")
    }

    /// 启动权限检查定时器
    /// 如果没有权限，每2秒尝试一次；如果有权限，每10秒检查一次
    private func startPermissionCheckTimer() {
        stopPermissionCheckTimer()

        let interval: TimeInterval = isMonitoringActive ? 10.0 : 2.0
        permissionCheckTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.checkAndRestartIfNeeded()
        }
    }

    private func stopPermissionCheckTimer() {
        permissionCheckTimer?.invalidate()
        permissionCheckTimer = nil
    }

    /// 检查权限并尝试重启监听器
    private func checkAndRestartIfNeeded() {
        // 如果已经在监听，不需要检查
        if isMonitoringActive && eventTap != nil {
            return
        }

        // 尝试创建事件 tap 来验证权限
        if hasAccessibilityPermission() {
            Logger.shared.info("检测到权限已授予，重启事件监听器...")
            restartMonitoring()
        }
    }

    /// 通过尝试创建事件 tap 来验证权限
    private func hasAccessibilityPermission() -> Bool {
        let eventMask = (1 << CGEventType.mouseMoved.rawValue)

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

        // 清理测试 tap
        if let testTap = testTap {
            let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, testTap, 0)
            if let source = source {
                CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
                CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            }
        }

        return hasPermission
    }

    func updateConfiguration(_ config: AppConfiguration) {
        self.configuration = config
    }

    func buildScreenMap() {
        screenMap.removeAll()
        screenActivityTimes.removeAll()

        let screens = NSScreen.screens
        let now = Date()
        for (index, screen) in screens.enumerated() {
            let screenId = "screen_\(index)"
            screenMap[screenId] = screen
            screenActivityTimes[screenId] = now
        }
        // 同时更新全局活动时间
        lastActivityTime = now
        Logger.shared.info("已检测到 \(screens.count) 个屏幕，活动时间已初始化，检测模式: \(configuration.detectionMode.displayName)")
    }

    // MARK: - Private Methods

    private func handleEvent(_ type: CGEventType, event: CGEvent) {
        // 如果在亮度测试模式，检测到任何输入就退出测试模式
        if BrightnessController.shared.isInTestMode() {
            BrightnessController.shared.exitTestMode()
            Logger.shared.info("检测到输入，退出亮度测试模式")
        }

        let now = Date()
        let location = event.location

        // 立即更新全局活动时间
        lastActivityTime = now

        // 通知有输入活动（用于唤醒手动熄灭的屏幕）
        onInputActivity?()

        switch type {
        case .mouseMoved, .leftMouseDragged, .rightMouseDragged:
            handleMouseEvent(location: location, timestamp: now)

        case .keyDown, .flagsChanged:
            handleKeyboardEvent(timestamp: now)

        default:
            break
        }

        // 调试日志 - 限制输出频率
        let timestamp = Int(now.timeIntervalSince1970)
        if timestamp % 5 == 0 {
            let eventName = type == .mouseMoved ? "鼠标移动" : type == .leftMouseDragged ? "左键拖动" : type == .rightMouseDragged ? "右键拖动" : type == .keyDown ? "按键" : type == .flagsChanged ? "修饰键" : "其他(\(type.rawValue))"
            Logger.shared.debug("[事件] \(eventName) 位置: (\(Int(location.x)), \(Int(location.y)))")
        }
    }

    private func handleMouseEvent(location: CGPoint, timestamp: Date) {
        if let screenId = getScreenId(at: location) {
            currentMouseScreenId = screenId
            lastActiveScreenId = screenId

            // 立即更新该屏幕的活动时间
            screenActivityTimes[screenId] = timestamp

            // 根据检测模式决定是否更新其他屏幕
            switch configuration.detectionMode {
            case .mouseMovement, .combined:
                // 鼠标移动会影响所有屏幕
                for id in screenMap.keys {
                    screenActivityTimes[id] = timestamp
                }
            case .mousePosition, .keyboardActivity:
                // 只更新当前鼠标所在的屏幕
                break
            }
        }
    }

    private func handleKeyboardEvent(timestamp: Date) {
        // 键盘活动唤醒所有屏幕
        switch configuration.detectionMode {
        case .keyboardActivity, .combined, .mousePosition:
            // 更新所有屏幕的活动时间
            for id in screenMap.keys {
                screenActivityTimes[id] = timestamp
            }
        case .mouseMovement:
            // 更新所有屏幕
            for id in screenMap.keys {
                screenActivityTimes[id] = timestamp
            }
        }
    }

    private func getScreenId(at point: CGPoint) -> String? {
        // CGEvent.location 返回的是 Core Graphics 坐标系（原点在左上角）
        // NSScreen.frame 使用的是 Cocoa 坐标系（原点在左下角）
        // 需要进行坐标转换：NS Y = 主屏幕高度 - CG Y

        let mainScreenHeight = NSScreen.main?.frame.height ?? 0
        let nsPoint = NSPoint(x: point.x, y: mainScreenHeight - point.y)

        for (screenId, screen) in screenMap {
            if screen.frame.contains(nsPoint) {
                return screenId
            }
        }

        // 如果没有找到，使用主屏幕
        if NSScreen.main != nil {
            for (screenId, screen) in screenMap {
                if screen == NSScreen.main {
                    return screenId
                }
            }
        }

        return nil
    }

    /// 获取指定屏幕的最后活动时间
    func getLastActivityTime(for screenId: String) -> Date {
        // 返回该屏幕的特定活动时间，如果没有则返回全局活动时间
        let time = screenActivityTimes[screenId] ?? lastActivityTime
        // 每10秒输出一次调试信息
        let timestamp = Int(Date().timeIntervalSince1970)
        if timestamp % 10 == 0 {
            Logger.shared.debug("[活动时间] \(screenId): \(Int(Date().timeIntervalSince(time)))s 前")
        }
        return time
    }

    /// 更新指定屏幕的最后活动时间（用于媒体播放时保持屏幕唤醒）
    func updateActivityTime(for screenId: String, time: Date = Date()) {
        screenActivityTimes[screenId] = time
        // 同时更新全局活动时间
        lastActivityTime = time
    }

    /// 检查事件监听器是否正在运行
    func isMonitoring() -> Bool {
        return isMonitoringActive && eventTap != nil && runLoopSource != nil
    }

    /// 重启监听（用于权限授予后）
    func restartMonitoring() {
        Logger.shared.info("重启事件监听器...")
        stopMonitoring()

        // 等待一小段时间确保资源释放
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            self?.startMonitoring()
        }
    }
}
