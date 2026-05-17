import Foundation
import Cocoa
import CoreGraphics
import IOKit.pwr_mgt
import IOKit.graphics

/// 屏幕亮度控制服务
/// 混合方案：优先使用系统亮度控制，失败则使用黑屏窗口
class BrightnessController: ObservableObject {
    static let shared = BrightnessController()

    private var isTestMode = false

    // 保存原始亮度（用于系统亮度控制）
    private var originalBrightness: [UInt32: Float] = [:]

    // 黑屏窗口（备用方案）
    private var blackoutWindows: [UInt32: NSWindow] = [:]

    // 使用黑屏窗口方案的标志
    private var usingBlackoutWindows = false

    private init() {}

    // MARK: - Public Methods

    /// 进入测试模式
    func enterTestMode() {
        guard !isTestMode else { return }
        isTestMode = true

        Logger.shared.info("进入亮度测试模式")

        // 优先尝试使用系统亮度控制
        if trySetSystemBrightness(toZero: true) {
            Logger.shared.info("使用系统亮度控制方案")
            usingBlackoutWindows = false
        } else {
            // 失败则使用黑屏窗口
            Logger.shared.info("系统亮度控制失败，使用黑屏窗口方案")
            usingBlackoutWindows = true
            createBlackoutWindows()
        }
    }

    /// 退出测试模式
    func exitTestMode() {
        guard isTestMode else { return }
        isTestMode = false

        Logger.shared.info("退出亮度测试模式")

        if usingBlackoutWindows {
            removeBlackoutWindows()
        } else {
            restoreSystemBrightness()
        }
    }

    /// 检查是否在测试模式
    func isInTestMode() -> Bool {
        return isTestMode
    }

    // MARK: - Private Methods - System Brightness

    /// 尝试使用系统亮度控制
    private func trySetSystemBrightness(toZero: Bool) -> Bool {
        var success = false
        let screens = NSScreen.screens

        for (_, screen) in screens.enumerated() {
            guard let screenNumber = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
                continue
            }

            let displayID = screenNumber.uint32Value

            if toZero {
                // 保存当前亮度
                if let brightness = getDisplayBrightness(displayID) {
                    originalBrightness[displayID] = brightness
                    Logger.shared.info("显示器 \(displayID) 原始亮度: \(brightness)")
                }

                // 设置为0
                if setDisplayBrightness(displayID, brightness: 0) {
                    success = true
                }
            } else {
                // 恢复亮度
                if let original = originalBrightness[displayID] {
                    if setDisplayBrightness(displayID, brightness: original) {
                        success = true
                    }
                }
            }
        }

        return success
    }

    /// 恢复系统亮度
    private func restoreSystemBrightness() {
        for (displayID, brightness) in originalBrightness {
            _ = setDisplayBrightness(displayID, brightness: brightness)
            Logger.shared.info("显示器 \(displayID) 恢复亮度: \(brightness)")
        }
        originalBrightness.removeAll()
    }

    /// 获取显示器亮度
    private func getDisplayBrightness(_ displayID: UInt32) -> Float? {
        // 尝试获取服务端口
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
            Logger.shared.warning("设置显示器 \(displayID) 亮度失败: \(result)")
            return false
        }

        return true
    }

    /// 获取显示器的 IOService
    private func displayService(for displayID: UInt32) -> io_service_t? {
        var iterator: io_iterator_t = 0

        // 匹配显示服务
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
            IOObjectRelease(iterator)
            return service
        }

        IOObjectRelease(iterator)
        return nil
    }

    // MARK: - Private Methods - Blackout Windows

    private func createBlackoutWindows() {
        let screens = NSScreen.screens

        for (_, screen) in screens.enumerated() {
            if let screenNumber = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber {
                let displayID = screenNumber.uint32Value
                createBlackoutWindow(for: displayID, screen: screen)
            }
        }
    }

    private func removeBlackoutWindows() {
        for (_, window) in blackoutWindows {
            window.close()
        }
        blackoutWindows.removeAll()
    }

    private func createBlackoutWindow(for displayID: UInt32, screen: NSScreen) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            if self.blackoutWindows[displayID] != nil {
                return
            }

            let frame = screen.frame
            let frameInScreen = CGRect(origin: .zero, size: frame.size)

            let window = NSWindow(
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

            window.contentView?.wantsLayer = true
            window.contentView?.layer?.backgroundColor = NSColor.black.cgColor

            window.setFrame(frame, display: true)
            window.orderFrontRegardless()

            self.blackoutWindows[displayID] = window
            Logger.shared.info("黑屏窗口: 已为显示器 \(displayID) 创建")
        }
    }
}
