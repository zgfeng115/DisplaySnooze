import Foundation
import SwiftUI

/// 菜单栏视图模型
class MenuBarViewModel: ObservableObject {
    @Published var screenStates: [ScreenState] = []
    @Published var isForcedAwakeAll: Bool = false
    @Published var temporaryAwakeUntil: Date?

    private let activityDetector = ActivityDetector.shared
    private let screenController = ScreenController.shared
    private let mediaDetector = MediaDetector.shared

    init() {
        loadScreenStates()
        setupBindings()
    }

    // MARK: - Screen State Management

    private func loadScreenStates() {
        screenStates = screenController.screenStates
    }

    private func setupBindings() {
        // 监听屏幕状态变化
        screenController.$screenStates
            .receive(on: RunLoop.main)
            .assign(to: &$screenStates)
    }

    // MARK: - Actions

    func toggleScreenEnabled(_ screenId: String) {
        if let index = screenStates.firstIndex(where: { $0.id == screenId }) {
            let newState = !screenStates[index].isEnabled
            screenController.setScreenEnabled(screenId, enabled: newState)
        }
    }

    func wakeAllScreens() {
        screenController.wakeAllScreens()
    }

    func sleepAllScreens() {
        screenController.sleepAllScreens()
    }

    /// 切换全局保持唤醒状态
    func toggleGlobalKeepAwake() {
        let newState = !isForcedAwakeAll
        isForcedAwakeAll = newState
        screenController.setAllForcedAwake(newState)
        Logger.shared.info("全局保持唤醒: \(newState ? "已启用" : "已取消")")
    }

    func setTemporaryAwake(duration: TimeInterval) {
        temporaryAwakeUntil = Date().addingTimeInterval(duration)
        screenController.setAllForcedAwake(true)
        Logger.shared.info("设置临时唤醒，持续 \(Int(duration)) 秒")
    }

    func cancelTemporaryAwake() {
        temporaryAwakeUntil = nil
        screenController.setAllForcedAwake(false)
        Logger.shared.info("取消临时唤醒")
    }

    func checkTemporaryAwake() {
        if let until = temporaryAwakeUntil, Date() > until {
            cancelTemporaryAwake()
        }
    }

    // MARK: - Formatters

    func formatRemainingTime(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds) / 60
        let secs = Int(seconds) % 60

        if minutes > 0 {
            return "\(minutes)分\(secs)秒"
        } else {
            return "\(secs)秒"
        }
    }

    func formatIdleTime(_ seconds: TimeInterval) -> String {
        return formatRemainingTime(seconds)
    }

    func formatTimeout(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds) / 60
        return "\(minutes)分钟"
    }
}
