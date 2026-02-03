import Foundation
import SwiftUI

/// 屏幕状态视图模型
class ScreenStatusViewModel: ObservableObject {
    @Published var screenStates: [ScreenState] = []

    private let screenController = ScreenController.shared
    private var updateTimer: Timer?

    init() {
        loadStates()
        startUpdating()
    }

    deinit {
        stopUpdating()
    }

    // MARK: - State Management

    private func loadStates() {
        screenStates = screenController.screenStates
    }

    private func startUpdating() {
        // 每秒更新一次
        updateTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.updateStates()
        }
    }

    private func stopUpdating() {
        updateTimer?.invalidate()
        updateTimer = nil
    }

    private func updateStates() {
        screenStates = screenController.screenStates
    }

    // MARK: - Display Helpers

    func getRemainingTime(for screenId: String) -> TimeInterval {
        guard let state = screenStates.first(where: { $0.id == screenId }) else {
            return 0
        }
        return state.remainingTime
    }

    func getIdleTime(for screenId: String) -> TimeInterval {
        guard let state = screenStates.first(where: { $0.id == screenId }) else {
            return 0
        }
        return state.idleTime
    }

    func isAboutToSleep(for screenId: String) -> Bool {
        guard let state = screenStates.first(where: { $0.id == screenId }) else {
            return false
        }
        return state.isAboutToSleep
    }

    func isSleeping(for screenId: String) -> Bool {
        guard let state = screenStates.first(where: { $0.id == screenId }) else {
            return false
        }
        return !state.isActive && state.isEnabled
    }

    func formatTime(_ seconds: TimeInterval) -> String {
        if seconds <= 0 {
            return "已熄灭"
        }

        let minutes = Int(seconds) / 60
        let secs = Int(seconds) % 60

        if minutes > 0 {
            return "\(minutes)分\(secs)秒"
        } else {
            return "\(secs)秒"
        }
    }

    func getProgress(for screenId: String) -> Double {
        guard let state = screenStates.first(where: { $0.id == screenId }) else {
            return 0
        }
        return min(1, max(0, state.idleTime / state.idleTimeout))
    }

    func getStatusColor(for screenId: String) -> Color {
        guard let state = screenStates.first(where: { $0.id == screenId }) else {
            return .gray
        }

        if !state.isEnabled {
            return .gray
        }

        if state.isForcedAwake {
            return .blue
        }

        if !state.isActive {
            return .red
        }

        if state.isAboutToSleep {
            return .orange
        }

        let progress = state.idleTime / state.idleTimeout
        if progress > 0.7 {
            return .yellow
        }
        return .green
    }

    func getStatusText(for screenId: String) -> String {
        guard let state = screenStates.first(where: { $0.id == screenId }) else {
            return "未知"
        }

        if !state.isEnabled {
            return "已禁用"
        }

        if state.isForcedAwake {
            return "保持唤醒"
        }

        if !state.isActive {
            return "已熄灭"
        }

        if state.isAboutToSleep {
            return "即将熄灭"
        }

        return "活跃"
    }
}
