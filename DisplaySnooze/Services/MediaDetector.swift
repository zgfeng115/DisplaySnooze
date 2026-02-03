import Foundation
import Cocoa

/// 媒体检测服务 - 检测媒体应用播放状态
/// 重构版：使用窗口面积比和位置检测全屏
class MediaDetector: ObservableObject {
    static let shared = MediaDetector()

    @Published var isMediaPlaying: Bool = false
    @Published var activeMediaApp: MediaApp?
    @Published var whitelist: [MediaApp] = MediaApp.defaultWhitelist

    private var workspace: NSWorkspace
    private var configuration: AppConfiguration = AppConfiguration()

    // 缓存全屏状态，避免频繁计算
    private var lastFullscreenCheckTime = Date()
    private var cachedFullscreenState = false

    private init() {
        self.workspace = NSWorkspace.shared
    }

    deinit {
    }

    // MARK: - Public Methods

    func startMonitoring() {
        Logger.shared.info("开始媒体应用监控")

        // 加载保存的白名单
        let savedWhitelist = PersistenceManager.shared.loadWhitelist()
        self.whitelist = savedWhitelist

        let enabledApps = savedWhitelist.filter { $0.isEnabled }
        Logger.shared.info("白名单已加载: \(savedWhitelist.count) 个应用，其中 \(enabledApps.count) 个已启用")
    }

    func stopMonitoring() {
        Logger.shared.info("停止媒体应用监控")
    }

    func updateConfiguration(_ config: AppConfiguration) {
        self.configuration = config
    }

    func updateWhitelist(_ list: [MediaApp]) {
        self.whitelist = list
        Logger.shared.info("已更新媒体应用白名单，共 \(list.count) 个应用")
    }

    /// 检查当前是否应该保持屏幕唤醒
    func shouldKeepScreenAwake() -> Bool {
        guard configuration.mediaDetectionEnabled else {
            return false
        }

        // 缓存机制：每秒最多检查一次
        let now = Date()
        if now.timeIntervalSince(lastFullscreenCheckTime) < 1.0 {
            return cachedFullscreenState
        }

        lastFullscreenCheckTime = now
        cachedFullscreenState = hasFullscreenMediaApp()

        return cachedFullscreenState
    }

    /// 检查指定屏幕是否有全屏媒体播放
    func hasFullscreenMediaOnScreen(at screenNumber: Int) -> Bool {
        guard configuration.mediaDetectionEnabled else {
            return false
        }

        guard screenNumber < NSScreen.screens.count else {
            return false
        }

        let targetScreen = NSScreen.screens[screenNumber]
        let targetFrame = targetScreen.frame

        let runningApps = workspace.runningApplications

        // 获取所有窗口信息
        guard let windowList = CGWindowListCopyWindowInfo([.excludeDesktopElements, .optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] else {
            return false
        }

        // 检查每个应用
        for app in runningApps {
            guard app.activationPolicy == .regular else { continue }

            let appName = app.localizedName ?? "Unknown"
            let bundleId = app.bundleIdentifier ?? "nil"

            // 获取该应用的所有窗口
            let appWindows = windowList.filter { ($0["kCGWindowOwnerPID"] as? Int32) == app.processIdentifier }
            if appWindows.isEmpty { continue }

            // 检查是否覆盖目标屏幕
            for window in appWindows {
                guard let bounds = window["kCGWindowBounds"] as? [String: Any],
                      let width = bounds["Width"] as? CGFloat,
                      let height = bounds["Height"] as? CGFloat,
                      let x = bounds["X"] as? CGFloat,
                      let y = bounds["Y"] as? CGFloat else {
                    continue
                }

                // 检查是否覆盖目标屏幕
                if isWindowFullscreen(
                    windowWidth: width, windowHeight: height,
                    windowX: x, windowY: y,
                    screenWidth: targetFrame.width, screenHeight: targetFrame.height,
                    screenX: targetFrame.origin.x, screenY: targetFrame.origin.y
                ) {
                    // 检查是否在白名单中
                    let inWhitelist = whitelist.contains(where: { $0.bundleIdentifier == bundleId })
                    let enabled = whitelist.first(where: { $0.bundleIdentifier == bundleId })?.isEnabled ?? true

                    // 如果不在白名单中，或者白名单中已启用，则保持唤醒
                    if !inWhitelist || enabled {
                        return true
                    }
                }
            }
        }

        return false
    }

    /// 检查是否有全屏媒体应用
    private func hasFullscreenMediaApp() -> Bool {
        let runningApps = workspace.runningApplications

        // 获取所有窗口信息（只获取一次）
        guard let windowList = CGWindowListCopyWindowInfo([.excludeDesktopElements, .optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] else {
            Logger.shared.info("无法获取窗口列表")
            return false
        }

        // 获取所有屏幕信息
        let screens = NSScreen.screens
        var screenFrames: [CGRect] = []
        for screen in screens {
            screenFrames.append(screen.frame)
        }

        let timestamp = Int(Date().timeIntervalSince1970)
        if timestamp % 10 == 0 {
            Logger.shared.info("全屏检测: \(runningApps.count)个应用, \(windowList.count)个窗口, 白名单\(whitelist.count)个")
        }

        // 检查每个应用
        for app in runningApps {
            guard app.activationPolicy == .regular else {
                continue
            }

            let appName = app.localizedName ?? "Unknown"
            let bundleId = app.bundleIdentifier ?? "nil"

            // 获取该应用的所有窗口
            let appWindows = windowList.filter { ($0["kCGWindowOwnerPID"] as? Int32) == app.processIdentifier }

            if appWindows.isEmpty {
                continue
            }

            // 检查是否覆盖任何屏幕
            for (_ /* windowIdx */, window) in appWindows.enumerated() {
                guard let bounds = window["kCGWindowBounds"] as? [String: Any],
                      let width = bounds["Width"] as? CGFloat,
                      let height = bounds["Height"] as? CGFloat,
                      let x = bounds["X"] as? CGFloat,
                      let y = bounds["Y"] as? CGFloat else {
                    continue
                }

                // 检查是否覆盖任何屏幕
                for (_ /* screenIdx */, screenFrame) in screenFrames.enumerated() {
                    if isWindowFullscreen(
                        windowWidth: width, windowHeight: height,
                        windowX: x, windowY: y,
                        screenWidth: screenFrame.width, screenHeight: screenFrame.height,
                        screenX: screenFrame.origin.x, screenY: screenFrame.origin.y
                    ) {
                        // 检查是否在白名单中
                        let inWhitelist = whitelist.contains(where: { $0.bundleIdentifier == bundleId })
                        let enabled = whitelist.first(where: { $0.bundleIdentifier == bundleId })?.isEnabled ?? true

                        Logger.shared.info("检测全屏: \(appName) 白名单:\(inWhitelist) 启用:\(enabled)")

                        // 如果不在白名单中，或者白名单中已启用，则保持唤醒
                        if !inWhitelist || enabled {
                            Logger.shared.info("✓ 检测到全屏应用: \(appName)")
                            return true
                        }
                    }
                }
            }
        }

        return false
    }

    /// 判断窗口是否全屏覆盖屏幕
    private func isWindowFullscreen(
        windowWidth: CGFloat, windowHeight: CGFloat,
        windowX: CGFloat, windowY: CGFloat,
        screenWidth: CGFloat, screenHeight: CGFloat,
        screenX: CGFloat, screenY: CGFloat
    ) -> Bool {
        // 位置容差：允许200px的偏差
        let positionTolerance: CGFloat = 200
        let xAligned = abs(windowX - screenX) < positionTolerance
        let yAligned = abs(windowY - screenY) < positionTolerance

        // 尺寸容差：允许200px的偏差
        let sizeTolerance: CGFloat = 200
        let widthMatch = abs(windowWidth - screenWidth) < sizeTolerance
        let heightMatch = abs(windowHeight - screenHeight) < sizeTolerance

        // 面积比：至少覆盖90%的屏幕面积
        let windowArea = windowWidth * windowHeight
        let screenArea = screenWidth * screenHeight
        let areaRatio = windowArea / screenArea
        let areaOK = areaRatio > 0.9

        return xAligned && yAligned && widthMatch && heightMatch && areaOK
    }
}
