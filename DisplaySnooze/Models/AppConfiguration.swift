import Foundation

/// 应用配置模型
struct AppConfiguration: Codable {
    // 检测模式
    enum DetectionMode: String, Codable, CaseIterable {
        case mouseMovement = "mouseMovement"
        case mousePosition = "mousePosition"
        case keyboardActivity = "keyboardActivity"
        case combined = "combined"

        var displayName: String {
            switch self {
            case .mouseMovement: return "鼠标移动"
            case .mousePosition: return "鼠标位置"
            case .keyboardActivity: return "键盘活动"
            case .combined: return "组合模式"
            }
        }
    }

    // 唤醒方式
    enum WakeMode: String, Codable, CaseIterable {
        case anyActivity = "anyActivity"
        case mouseEnter = "mouseEnter"
        case keyboardWakeLast = "keyboardWakeLast"

        var displayName: String {
            switch self {
            case .anyActivity: return "任意活动"
            case .mouseEnter: return "鼠标移入"
            case .keyboardWakeLast: return "键盘唤醒最后活动屏幕"
            }
        }
    }

    var detectionMode: DetectionMode
    var wakeMode: WakeMode
    var launchAtLogin: Bool
    var showNotifications: Bool
    var notifyBeforeSleep: Bool
    var mediaDetectionEnabled: Bool
    var mediaOnlyFullscreen: Bool
    var logLevel: LogLevel
    var preIdleDuration: TimeInterval  // 前置待机时长（秒）

    // 默认配置
    init() {
        self.detectionMode = .mousePosition  // 改为只更新当前鼠标所在屏幕
        self.wakeMode = .anyActivity
        self.launchAtLogin = false
        self.showNotifications = true
        self.notifyBeforeSleep = true
        self.mediaDetectionEnabled = true
        self.mediaOnlyFullscreen = true
        self.logLevel = .info
        self.preIdleDuration = 10.0  // 默认10秒前置待机
    }
}

/// 日志级别
enum LogLevel: String, Codable, CaseIterable {
    case debug = "DEBUG"
    case info = "INFO"
    case warning = "WARN"
    case error = "ERROR"
}
