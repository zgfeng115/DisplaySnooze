import Foundation

/// 屏幕状态数据模型
struct ScreenState: Identifiable, Codable {
    let id: String
    var name: String
    var screenNumber: Int  // 保留用于UI显示顺序
    let displayID: UInt32  // 显示器的唯一ID (CGDirectDisplayID)
    var lastActivityTime: Date
    var isActive: Bool
    var isForcedAwake: Bool
    var idleTimeout: TimeInterval  // 秒
    var isEnabled: Bool
    var preIdleCompleted: Bool = false  // 前置待机是否完成
    var countdownStartTime: Date? = nil  // 倒计时开始时间

    init(id: String, name: String, screenNumber: Int, displayID: UInt32, idleTimeout: TimeInterval = 300) {
        self.id = id
        self.name = name
        self.screenNumber = screenNumber
        self.displayID = displayID
        self.lastActivityTime = Date()
        self.isActive = true
        self.isForcedAwake = false
        self.idleTimeout = idleTimeout
        self.isEnabled = true
        self.preIdleCompleted = false
        self.countdownStartTime = nil
    }

    /// 获取闲置时长（秒）
    var idleTime: TimeInterval {
        Date().timeIntervalSince(lastActivityTime)
    }

    /// 获取剩余时间（秒）- 前置待机期间显示完整时间，前置待机完成后显示倒计时
    var remainingTime: TimeInterval {
        if !preIdleCompleted {
            // 前置待机期间，显示完整的超时时间（不倒计时）
            return idleTimeout
        } else if let startTime = countdownStartTime {
            // 前置待机完成后，从开始倒计时的时间点计算
            let elapsed = Date().timeIntervalSince(startTime)
            return max(0, idleTimeout - elapsed)
        } else {
            // 默认情况下显示完整时间
            return idleTimeout
        }
    }

    /// 是否即将熄灭（30秒内）
    var isAboutToSleep: Bool {
        remainingTime <= 30 && remainingTime > 0 && isEnabled && !isForcedAwake
    }

    /// 是否应该熄灭
    var shouldSleep: Bool {
        remainingTime <= 0 && isEnabled && !isForcedAwake
    }

    /// 更新活动时间
    mutating func updateActivity() {
        lastActivityTime = Date()
        isActive = true
    }

    /// 设置强制唤醒状态
    mutating func setForcedAwake(_ forced: Bool) {
        isForcedAwake = forced
    }
}
