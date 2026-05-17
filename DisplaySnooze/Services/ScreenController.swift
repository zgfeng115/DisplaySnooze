import Foundation
import Cocoa
import IOKit.pwr_mgt
import CoreGraphics
import IOKit.graphics

/// 屏幕控制服务 - 控制屏幕的亮灭状态
/// 混合方案：优先使用系统亮度控制，失败则使用黑屏窗口
class ScreenController: ObservableObject {
    static let shared = ScreenController()

    @Published var screenStates: [ScreenState] = []

    private var updateTimer: Timer?
    private var slowCheckTimer: Timer?  // 10秒间隔的前置待机检查定时器
    private var assertionID: IOPMAssertionID = 0

    // 黑屏窗口 - 使用 displayID 管理（备用方案）
    private var blackoutWindows: [UInt32: BlackoutWindow] = [:]

    // 记录哪些屏幕使用了亮度控制（用于唤醒时恢复）
    private var usingBrightnessControl: [UInt32: Bool] = [:]

    // 保存原始亮度
    private var originalBrightness: [UInt32: Float] = [:]

    // 全局配置
    private var configuration: AppConfiguration = AppConfiguration()

    // 程序退出处理
    private var isShuttingDown = false

    // 强制熄灭标志 - 手动熄灭时不因媒体播放而自动唤醒
    private var isForceSleep = false

    // 鼠标隐藏状态
    private var isCursorHidden = false

    private init() {
        initializeScreenStates()
        loadScreenTimeouts()  // 加载保存的超时配置
        setupExitHandler()
        setupInputActivityCallback()  // 设置输入活动回调
    }

    // MARK: - Setup

    private func setupInputActivityCallback() {
        // 注册输入活动回调 - 当检测到输入时唤醒手动熄灭的屏幕
        ActivityDetector.shared.onInputActivity = { [weak self] in
            guard let self = self else { return }
            // 如果处于强制熄灭状态，检测到输入时唤醒所有屏幕
            if self.isForceSleep {
                Logger.shared.info("检测到输入，唤醒强制熄灭的屏幕")
                self.wakeAllScreens()
            }
        }
    }

    // MARK: - Exit Handler

    private func setupExitHandler() {
        // 监听应用终止通知
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in
            self?.cleanup()
        }

        // 监听屏幕变化通知（如显示器断开连接）
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            self?.rebuildScreenStates()
        }
    }

    private func cleanup() {
        guard !isShuttingDown else { return }
        isShuttingDown = true

        Logger.shared.info("清理屏幕状态...")

        // 移除所有黑屏窗口
        DispatchQueue.main.sync { [weak self] in
            self?.removeAllBlackoutWindows()
        }

        // 关闭定时器
        updateTimer?.invalidate()
    }

    deinit {
        cleanup()
    }

    // MARK: - Public Methods

    func startMonitoring() {
        Logger.shared.info("开始屏幕状态监控（前置待机: \(configuration.preIdleDuration)s）")

        // 每秒检查一次，内部根据状态决定行为
        // 使用 Timer(timeInterval:) 手动添加到 .common，确保 tracking mode 下也能触发
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.updateScreenStates()
        }
        RunLoop.main.add(timer, forMode: .common)
        updateTimer = timer
    }

    /// 重置屏幕的前置待机状态（有输入时调用）
    private func resetPreIdle(for screenId: String) {
        if let index = screenStates.firstIndex(where: { $0.id == screenId }) {
            screenStates[index].preIdleCompleted = false
            screenStates[index].countdownStartTime = nil
        }
    }

    func stopMonitoring() {
        updateTimer?.invalidate()
        updateTimer = nil
        slowCheckTimer?.invalidate()
        slowCheckTimer = nil
        Logger.shared.info("停止屏幕状态监控")
    }

    func initializeScreenStates() {
        screenStates.removeAll()
        let screens = NSScreen.screens

        for (index, screen) in screens.enumerated() {
            let screenId = "screen_\(index)"
            let (name, displayID) = getScreenInfo(screen: screen, index: index)
            let state = ScreenState(id: screenId, name: name, screenNumber: index, displayID: displayID)
            screenStates.append(state)
        }

        Logger.shared.info("已初始化 \(screenStates.count) 个屏幕状态")
    }

    func rebuildScreenStates() {
        // 保存现有状态（使用 displayID 匹配）
        var existingStates: [UInt32: ScreenState] = [:]
        for state in screenStates {
            existingStates[state.displayID] = state
        }

        screenStates.removeAll()
        let screens = NSScreen.screens

        // 获取当前所有屏幕的 displayID
        var currentDisplayIDs: Set<UInt32> = []
        for (index, screen) in screens.enumerated() {
            let (_, displayID) = getScreenInfo(screen: screen, index: index)
            currentDisplayIDs.insert(displayID)
        }

        // 清理断开连接的屏幕的黑屏窗口
        for (displayID, _) in blackoutWindows {
            if !currentDisplayIDs.contains(displayID) {
                removeBlackoutWindow(for: displayID)
                Logger.shared.info("屏幕 \(displayID) 已断开，关闭其黑屏窗口")
            }
        }

        // 清理亮度控制状态
        for displayID in Array(usingBrightnessControl.keys) {
            if !currentDisplayIDs.contains(displayID) {
                usingBrightnessControl.removeValue(forKey: displayID)
                originalBrightness.removeValue(forKey: displayID)
                Logger.shared.debug("清理断开屏幕 \(displayID) 的亮度控制状态")
            }
        }

        for (index, screen) in screens.enumerated() {
            let screenId = "screen_\(index)"
            let (name, displayID) = getScreenInfo(screen: screen, index: index)

            if let existing = existingStates[displayID] {
                // 保留原有状态（超时设置等）
                var state = existing
                state.name = name
                state.screenNumber = index
                screenStates.append(state)
            } else {
                // 新屏幕
                let state = ScreenState(id: screenId, name: name, screenNumber: index, displayID: displayID)
                screenStates.append(state)
            }
        }

        // 重新加载用户保存的超时时间，避免重建后丢失设置（修复：设置3分钟却显示5分钟）
        loadScreenTimeouts()

        Logger.shared.info("已重建屏幕状态，当前 \(screenStates.count) 个")
    }

    func updateScreenStates() {
        guard !isShuttingDown else { return }

        let detector = ActivityDetector.shared
        let mediaDetector = MediaDetector.shared

        for index in 0..<screenStates.count {
            let screenId = screenStates[index].id

            // 检查这个屏幕是否有媒体播放（每个屏幕独立检测）
            let hasMediaPlayingOnThisScreen = mediaDetector.hasFullscreenMediaOnScreen(at: screenStates[index].screenNumber)

            // 如果有媒体播放，更新该屏幕的活动时间（停止闲置计时）
            if hasMediaPlayingOnThisScreen {
                let now = Date()
                detector.updateActivityTime(for: screenId, time: now)
                // 媒体播放时重置前置待机和倒计时
                screenStates[index].preIdleCompleted = false
                screenStates[index].countdownStartTime = nil
            }

            // 获取最新的活动时间
            let lastActivity = detector.getLastActivityTime(for: screenId)
            let idleTime = Date().timeIntervalSince(lastActivity)

            // 同步活动时间到 ScreenState
            screenStates[index].lastActivityTime = lastActivity

            // === 前置待机阶段 ===
            // 闲置时间小于配置的前置待机时长
            if idleTime < configuration.preIdleDuration {
                // 前置待机未完成，确保状态正确
                screenStates[index].preIdleCompleted = false
                screenStates[index].countdownStartTime = nil
                // 前置待机期间：检查是否需要唤醒屏幕（有输入活动时）
                if !screenStates[index].isActive && !isForceSleep {
                    wakeScreen(at: index)
                    screenStates[index].isActive = true
                    Logger.shared.info("屏幕 \(screenStates[index].name) 检测到活动，已唤醒")
                }
                // 前置待机期间不检查熄屏
                continue
            }

            // === 前置待机完成，开始倒计时 ===
            if !screenStates[index].preIdleCompleted {
                screenStates[index].preIdleCompleted = true
                screenStates[index].countdownStartTime = Date()
                Logger.shared.info("屏幕 \(screenStates[index].name) 完成前置待机（\(Int(idleTime))s），开始闲置倒计时")
            }

            // === 闲置倒计时阶段 ===
            // 检查是否应该熄屏（根据倒计时开始时间计算）
            if shouldScreenSleep(screenId: screenId, idleTimeout: screenStates[index].idleTimeout, hasMedia: hasMediaPlayingOnThisScreen) {
                if screenStates[index].isActive {
                    sleepScreen(at: index)
                    screenStates[index].isActive = false
                }
            } else if !screenStates[index].isActive && !isForceSleep {
                // 只有非强制熄灭状态下才自动唤醒
                wakeScreen(at: index)
                screenStates[index].isActive = true
                Logger.shared.info("屏幕 \(screenStates[index].name) 自动唤醒")
            }
        }
    }

    /// 检查屏幕是否应该熄灭（考虑倒计时）
    private func shouldScreenSleep(screenId: String, idleTimeout: TimeInterval, hasMedia: Bool) -> Bool {
        // 如果有媒体播放，不熄屏
        if hasMedia {
            return false
        }

        // 获取该屏幕的状态
        guard let index = screenStates.firstIndex(where: { $0.id == screenId }) else {
            return false
        }
        let state = screenStates[index]

        // 未启用或强制唤醒，不熄屏
        guard state.isEnabled && !state.isForcedAwake else {
            return false
        }

        // 前置待机未完成，不熄屏
        guard state.preIdleCompleted else {
            return false
        }

        // 计算倒计时剩余时间
        if let startTime = state.countdownStartTime {
            let elapsed = Date().timeIntervalSince(startTime)
            let remaining = idleTimeout - elapsed
            return remaining <= 0
        }

        return false
    }

    func setScreenTimeout(_ screenId: String, timeout: TimeInterval) {
        if let index = screenStates.firstIndex(where: { $0.id == screenId }) {
            screenStates[index].idleTimeout = timeout
            Logger.shared.info("屏幕 \(screenStates[index].name) 超时设置为 \(Int(timeout)) 秒")
        }
    }

    func setScreenEnabled(_ screenId: String, enabled: Bool) {
        if let index = screenStates.firstIndex(where: { $0.id == screenId }) {
            screenStates[index].isEnabled = enabled
            Logger.shared.info("屏幕 \(screenStates[index].name) \(enabled ? "已启用" : "已禁用")")
        }
    }

    func setForcedAwake(_ screenId: String, forced: Bool) {
        if let index = screenStates.firstIndex(where: { $0.id == screenId }) {
            screenStates[index].setForcedAwake(forced)
            Logger.shared.info("屏幕 \(screenStates[index].name) \(forced ? "强制保持唤醒" : "恢复正常")")
        }
    }

    func setAllForcedAwake(_ forced: Bool) {
        for index in 0..<screenStates.count {
            screenStates[index].setForcedAwake(forced)
        }
        Logger.shared.info("所有屏幕 \(forced ? "强制保持唤醒" : "恢复正常")")
    }

    /// 加载保存的屏幕超时配置
    func loadScreenTimeouts() {
        let timeouts = PersistenceManager.shared.loadScreenTimeouts()
        for (screenId, timeout) in timeouts {
            if let index = screenStates.firstIndex(where: { $0.id == screenId }) {
                screenStates[index].idleTimeout = timeout
                Logger.shared.debug("加载屏幕 \(screenStates[index].name) 超时: \(Int(timeout)) 秒")
            }
        }
    }

    func wakeAllScreens() {
        isForceSleep = false  // 清除强制熄灭标志

        // 重置所有活动时间（关键！）
        ActivityDetector.shared.buildScreenMap()

        // 显示鼠标指针
        showCursor()

        // 重置所有屏幕的前置待机状态和倒计时
        for index in 0..<screenStates.count {
            screenStates[index].preIdleCompleted = false
            screenStates[index].countdownStartTime = nil
            wakeScreen(at: index)
            screenStates[index].isActive = true
            Logger.shared.debug("重置屏幕 \(screenStates[index].name) 的所有计时状态")
        }

        Logger.shared.info("唤醒所有屏幕（已重置所有计时）")
    }

    func sleepAllScreens() {
        isForceSleep = true  // 设置强制熄灭标志
        // 隐藏鼠标指针
        hideCursor()
        for index in 0..<screenStates.count {
            sleepScreen(at: index)
            screenStates[index].isActive = false
        }
        Logger.shared.info("熄灭所有屏幕 (强制)")
    }

    // MARK: - Private Methods

    /// 获取屏幕信息（名称和显示器ID）
    private func getScreenInfo(screen: NSScreen, index: Int) -> (name: String, displayID: UInt32) {
        // 获取显示器ID
        var displayID: UInt32 = 0
        if let screenNumber = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber {
            displayID = screenNumber.uint32Value
        }

        // 判断是否是主显示器
        let isMain = screen == NSScreen.main
        let mainSuffix = isMain ? " (主屏)" : ""
        let size = screen.frame.size
        let name = "显示器 \(index + 1)\(mainSuffix) (\(Int(size.width))×\(Int(size.height)))"

        return (name, displayID)
    }

    // MARK: - Sleep/Wake (混合方案：亮度控制 + 黑屏窗口回退)

    private func sleepScreen(at index: Int) {
        let displayID = screenStates[index].displayID
        let screenName = screenStates[index].name
        let screen = NSScreen.screens[index]

        // 若鼠标恰好在该屏幕，隐藏光标
        if screen.frame.contains(NSEvent.mouseLocation) {
            hideCursor()
        }

        // 方案1: 尝试使用系统亮度控制
        if let currentBrightness = getDisplayBrightness(displayID) {
            originalBrightness[displayID] = currentBrightness
            Logger.shared.info("屏幕 \(screenName) 原始亮度: \(currentBrightness)")

            if setDisplayBrightness(displayID, brightness: 0) {
                usingBrightnessControl[displayID] = true
                Logger.shared.info("屏幕 \(screenName) 已熄灭 (亮度控制)")
                return
            }
        }

        // 方案2: 亮度控制失败，使用黑屏窗口
        usingBrightnessControl[displayID] = false
        createBlackoutWindow(for: displayID, screen: screen)
        Logger.shared.info("屏幕 \(screenName) 已熄灭 (黑屏覆盖)")
    }

    private func wakeScreen(at index: Int) {
        let displayID = screenStates[index].displayID
        let screenName = screenStates[index].name

        // 重置计时状态（关键！）
        screenStates[index].preIdleCompleted = false
        screenStates[index].countdownStartTime = nil

        // 显示鼠标指针
        showCursor()

        // 根据熄灭时使用的方法唤醒
        if usingBrightnessControl[displayID] == true, let original = originalBrightness[displayID] {
            // 使用亮度控制恢复
            if setDisplayBrightness(displayID, brightness: original) {
                Logger.shared.info("屏幕 \(screenName) 已唤醒 (亮度恢复到 \(original))")
            } else {
                Logger.shared.warning("屏幕 \(screenName) 亮度恢复失败")
            }
            usingBrightnessControl.removeValue(forKey: displayID)
            originalBrightness.removeValue(forKey: displayID)
        } else {
            // 移除黑屏窗口
            removeBlackoutWindow(for: displayID)
            Logger.shared.info("屏幕 \(screenName) 已唤醒 (移除黑屏)")
        }
    }

    /// 创建黑屏窗口 - 完全覆盖模式（包括菜单栏）
    private func createBlackoutWindow(for displayID: UInt32, screen: NSScreen) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            // 如果该屏幕已经有黑屏窗口，不重复创建
            if self.blackoutWindows[displayID] != nil {
                return
            }

            // NSScreen 的 frame 是全局坐标系，直接使用
            let frame = screen.frame
            let frameInScreen = CGRect(origin: .zero, size: frame.size)

            let window = BlackoutWindow(
                contentRect: frameInScreen,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false,
                screen: screen
            )

            window.backgroundColor = .black
            window.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))
            window.collectionBehavior = [
                .canJoinAllSpaces,
                .fullScreenAuxiliary,
                .fullScreenDisallowsTiling,
                .stationary,
                .ignoresCycle
            ]
            window.isReleasedWhenClosed = false
            window.hidesOnDeactivate = false
            window.ignoresMouseEvents = false

            // 设置黑色背景
            window.contentView?.wantsLayer = true
            window.contentView?.layer?.backgroundColor = NSColor.black.cgColor

            // 确保窗口可以接受鼠标事件
            window.acceptsMouseMovedEvents = true

            // 设置点击回调
            let capturedDisplayID = displayID
            Logger.shared.info("设置黑屏窗口点击回调 displayID: \(capturedDisplayID)")
            window.onClick = { [weak self] in
                Logger.shared.info("点击黑屏窗口，唤醒屏幕 \(capturedDisplayID)")
                guard let self = self else { return }
                if let index = self.screenStates.firstIndex(where: { $0.displayID == capturedDisplayID }) {
                    // 清除强制熄灭标志，允许自动唤醒
                    self.isForceSleep = false
                    self.wakeScreen(at: index)
                    self.screenStates[index].isActive = true
                    // 重置计时状态
                    self.screenStates[index].preIdleCompleted = false
                    self.screenStates[index].countdownStartTime = nil
                } else {
                    // 兜底：屏幕已断开连接，直接关闭黑屏窗口
                    Logger.shared.info("屏幕 \(capturedDisplayID) 已不存在，直接关闭黑屏窗口")
                    self.removeBlackoutWindow(for: capturedDisplayID)
                    self.showCursor()
                }
            }

            // 设置窗口 frame 到屏幕的全局位置
            window.setFrame(frame, display: true)
            window.orderFrontRegardless()

            self.blackoutWindows[displayID] = window
            Logger.shared.info("已为显示器 \(displayID) 创建黑屏窗口（支持点击退出）")
        }
    }

    private func removeBlackoutWindow(for displayID: UInt32) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            if let window = self.blackoutWindows.removeValue(forKey: displayID) {
                // 清除回调避免循环引用
                window.onClick = nil
                window.close()
                Logger.shared.debug("已移除显示器 \(displayID) 的黑屏窗口")
            }
        }
    }

    private func removeAllBlackoutWindows() {
        for (_, window) in blackoutWindows {
            window.onClick = nil
            window.close()
        }
        blackoutWindows.removeAll()
        usingBrightnessControl.removeAll()
        originalBrightness.removeAll()
        // 确保显示鼠标指针
        showCursor()
    }

    // MARK: - Brightness Control

    /// 获取显示器亮度
    private func getDisplayBrightness(_ displayID: UInt32) -> Float? {
        guard let service = displayService(for: displayID) else {
            return nil
        }

        var brightness: Float = 0
        let result = IODisplayGetFloatParameter(
            service,
            0,
            kIODisplayBrightnessKey as CFString,
            &brightness
        )

        IOObjectRelease(service)
        return result == kIOReturnSuccess ? brightness : nil
    }

    /// 设置显示器亮度
    private func setDisplayBrightness(_ displayID: UInt32, brightness: Float) -> Bool {
        guard let service = displayService(for: displayID) else {
            return false
        }

        let result = IODisplaySetFloatParameter(
            service,
            0,
            kIODisplayBrightnessKey as CFString,
            brightness
        )

        IOObjectRelease(service)

        if result != kIOReturnSuccess {
            Logger.shared.debug("设置显示器 \(displayID) 亮度失败: \(result)")
            return false
        }

        return true
    }

    /// 获取显示器的 IOService
    private func displayService(for displayID: UInt32) -> io_service_t? {
        var iterator: io_iterator_t = 0

        let result = IOServiceGetMatchingServices(
            kIOMainPortDefault,
            IOServiceMatching("IODisplayConnect"),
            &iterator
        )

        guard result == kIOReturnSuccess else {
            return nil
        }

        var service: io_service_t = 0
        while case let nextService = IOIteratorNext(iterator), nextService != 0 {
            service = nextService

            // 简化：尝试使用这个服务
            // 注意：这里没有严格的验证，因为获取正确的 displayID 对应的服务很复杂
            IOObjectRelease(iterator)
            return service
        }

        IOObjectRelease(iterator)
        return nil
    }

    // MARK: - Cursor Management

    /// 隐藏鼠标指针
    private func hideCursor() {
        guard !isCursorHidden else { return }
        NSCursor.hide()
        isCursorHidden = true
        Logger.shared.debug("已隐藏鼠标指针")
    }

    /// 显示鼠标指针
    private func showCursor() {
        guard isCursorHidden else { return }
        NSCursor.unhide()
        isCursorHidden = false
        Logger.shared.debug("已显示鼠标指针")
    }

    // MARK: - Power Assertion

    func preventSystemSleep() {
        let reason = "DisplaySnooze is keeping system awake" as CFString

        let result = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason,
            &assertionID
        )

        if result == kIOReturnSuccess {
            Logger.shared.info("已启用系统防休眠")
        }
    }

    func allowSystemSleep() {
        if assertionID != 0 {
            IOPMAssertionRelease(assertionID)
            assertionID = 0
            Logger.shared.info("已禁用系统防休眠")
        }
    }
}

// MARK: - BlackoutWindow (支持点击退出的黑屏窗口)

/// 支持点击退出的黑屏窗口
class BlackoutWindow: NSWindow {
    var onClick: (() -> Void)?

    override func mouseDown(with event: NSEvent) {
        Logger.shared.info("黑屏窗口 mouseDown: location(\(event.locationInWindow.x), \(event.locationInWindow.y))")
        super.mouseDown(with: event)
        Logger.shared.info("黑屏窗口点击回调执行")
        onClick?()
    }

    override func keyDown(with event: NSEvent) {
        Logger.shared.info("黑屏窗口 keyDown: \(event.keyCode)")
        super.keyDown(with: event)
        onClick?()
    }

    override var canBecomeKey: Bool {
        return true
    }

    override var canBecomeMain: Bool {
        return true
    }
}
