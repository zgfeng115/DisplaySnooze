import SwiftUI
import AppKit

#if canImport(ServiceManagement)
import ServiceManagement
#endif

// 主入口 - 使用 AppKit 启动，避免 SwiftUI 自动创建窗口
@main
struct DisplaySnoozeLauncher {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}

/// 应用委托
class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var permissionWindow: NSWindow?
    private var settingsWindow: NSWindow?
    private var hasShownPermissionGuide = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        Logger.shared.info("=== 应用启动 ===")

        // 设置应用
        setupApp()
        setupMenuBar()

        // 设置权限授予后的回调
        setupPermissionCallback()

        // 检查权限并显示引导
        checkAndShowPermissionGuide()

        // 启动服务
        Logger.shared.info("准备启动服务...")
        startServices()

        // 注册系统休眠/唤醒通知
        setupPowerNotifications()

        Logger.shared.info("DisplaySnooze 已启动")
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // 不要关闭应用，因为这是菜单栏应用
        return false
    }

    // MARK: - NSWindowDelegate

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        // 窗口关闭时不退出程序
        Logger.shared.debug("窗口即将关闭: \(sender.title)")
        return true
    }

    func windowWillClose(_ notification: Notification) {
        Logger.shared.debug("窗口已关闭")
        // 不调用 terminate，保持程序运行
    }

    func applicationWillTerminate(_ notification: Notification) {
        // 停止服务
        stopServices()

        Logger.shared.info("DisplaySnooze 已退出")
    }

    // MARK: - Setup

    private func setupApp() {
        // 设置应用为仅代理应用（不显示在 Dock）
        NSApp.setActivationPolicy(.accessory)

        // 加载配置
        let config = PersistenceManager.shared.loadConfiguration()

        // 设置开机登录
        #if canImport(ServiceManagement)
        if #available(macOS 13.0, *) {
            if config.launchAtLogin {
                try? SMAppService.mainApp.register()
            }
        }
        #endif
    }

    private func setupMenuBar() {
        Logger.shared.info("设置菜单栏")
        // 创建状态栏按钮
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem?.button {
            // 优先使用 AppIcon，如果找不到则使用系统图标
            var appIcon: NSImage?

            // 方法1：从 Bundle 加载 AppIcon.icns
            if let iconPath = Bundle.main.path(forResource: "AppIcon", ofType: "icns") {
                appIcon = NSImage(contentsOfFile: iconPath)
                Logger.shared.info("从 Bundle 加载 AppIcon: \(iconPath)")
            }

            // 方法2：尝试加载 AppIcon (不带扩展名)
            if appIcon == nil {
                appIcon = NSImage(named: "AppIcon")
                if appIcon != nil {
                    Logger.shared.info("从资源加载 AppIcon")
                }
            }

            // 方法3：使用 SF Symbol 作为备用
            if appIcon == nil {
                appIcon = NSImage(systemSymbolName: "display", accessibilityDescription: "DisplaySnooze")
                appIcon?.isTemplate = true
                Logger.shared.info("使用系统图标作为备用")
            }

            if let image = appIcon {
                let iconSize: CGFloat = 16
                image.size = NSSize(width: iconSize, height: iconSize)
                // 使用模板渲染以适应菜单栏样式
                image.isTemplate = true
                button.image = image
            }
            button.action = #selector(togglePopover)
            button.target = self
        }

        // 创建弹出面板
        popover = NSPopover()
        popover?.contentSize = NSSize(width: 320, height: 400)
        popover?.behavior = .transient
        popover?.contentViewController = NSHostingController(rootView: MenuBarView())
        popover?.animates = false
    }

    // MARK: - Power Management

    private func setupPowerNotifications() {
        // 监听系统即将休眠
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(systemWillSleep),
            name: NSWorkspace.willSleepNotification,
            object: nil
        )

        // 监听系统唤醒
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(systemDidWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )

        Logger.shared.info("已注册系统休眠/唤醒通知")
    }

    @objc private func systemWillSleep() {
        Logger.shared.info("系统即将休眠，自动唤醒所有屏幕")
        // 休眠前唤醒所有屏幕，避免休眠后残留黑屏
        ScreenController.shared.wakeAllScreens()
    }

    @objc private func systemDidWake() {
        Logger.shared.info("系统已唤醒，重新初始化服务")
        // 唤醒后重启服务
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.restartServices()
        }
    }

    private func restartServices() {
        Logger.shared.info("重启服务...")
        stopServices()
        // 延迟启动确保系统完全恢复
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.startServices()
            Logger.shared.info("服务已重启完成")
        }
    }

    private func setupPermissionCallback() {
        // 设置权限授予后的回调：记录日志
        // ActivityDetector 会自动检测权限并重启监听器
        PermissionManager.shared.setPermissionGrantedCallback {
            Logger.shared.info("检测到权限已授予")
        }
    }

    private func checkAndShowPermissionGuide() {
        Logger.shared.info("检查权限...")

        // 刷新权限状态
        PermissionManager.shared.refreshPermissions()

        // 延迟检查，确保权限状态已更新
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            let permissionManager = PermissionManager.shared

            // 检查是否已授予必要权限
            if !permissionManager.permissionStatus.isComplete {
                Logger.shared.info("权限不完整，显示引导窗口")
                self?.showPermissionGuide()
            } else {
                Logger.shared.info("权限已完整")
            }
        }
    }

    private func showPermissionGuide() {
        guard !hasShownPermissionGuide else { return }
        hasShownPermissionGuide = true

        // 创建权限引导窗口
        let hostingView = NSHostingController(rootView: PermissionGuideView())
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 500, height: 500),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "DisplaySnooze 权限设置"
        window.contentViewController = hostingView
        window.center()
        window.makeKeyAndOrderFront(nil)

        // 设置为浮动窗口
        window.level = .floating

        permissionWindow = window

        Logger.shared.info("已显示权限引导窗口")
    }

    private func hidePermissionGuide() {
        permissionWindow?.close()
        permissionWindow = nil
    }

    // MARK: - Services

    private func startServices() {
        Logger.shared.info("启动 ActivityDetector...")
        ActivityDetector.shared.startMonitoring()

        Logger.shared.info("启动 ScreenController...")
        ScreenController.shared.startMonitoring()

        Logger.shared.info("启动 MediaDetector...")
        MediaDetector.shared.startMonitoring()

        // 清理旧日志
        Logger.shared.cleanOldLogs()

        Logger.shared.info("所有服务已启动")
    }

    private func stopServices() {
        Logger.shared.info("停止服务...")
        ActivityDetector.shared.stopMonitoring()
        ScreenController.shared.stopMonitoring()
        MediaDetector.shared.stopMonitoring()
    }

    // MARK: - Permissions

    private func checkAccessibilityPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        let accessEnabled = AXIsProcessTrustedWithOptions(options as CFDictionary)

        if !accessEnabled {
            Logger.shared.warning("辅助功能权限未授予")
            NotificationManager.shared.notifyPermissionNeeded(permission: "辅助功能")
        } else {
            Logger.shared.info("辅助功能权限已授予")
        }
    }

    // MARK: - Actions

    @objc private func togglePopover() {
        guard let popover = popover else { return }

        if popover.isShown {
            popover.performClose(nil)
        } else {
            if let button = statusItem?.button {
                popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            }
        }
    }

    func closePopover() {
        guard let popover = popover else { return }
        if popover.isShown {
            popover.close()
            Logger.shared.debug("Popover 已关闭")
        }
    }

    func openSettingsWindow() {
        closePopover()

        if let existing = settingsWindow, existing.isVisible {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 700, height: 500),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "DisplaySnooze 设置"
        window.contentViewController = NSHostingController(rootView: SettingsView())
        window.center()
        window.isReleasedWhenClosed = false
        settingsWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func showPermissionSettings() {
        showPermissionGuide()
    }

    func quitApp() {
        NSApplication.shared.terminate(nil)
    }
}
