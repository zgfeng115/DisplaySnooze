import Foundation
import os.log
import Combine

/// 日志工具
class Logger: ObservableObject {
    static let shared = Logger()

    private let logger: OSLog
    private(set) var logLevel: LogLevel

    /// 日志启用状态
    @Published var isLoggingEnabled: Bool = true

    private init() {
        logger = OSLog(subsystem: "com.displaysnooze.app", category: "DisplaySnooze")
        let saved = UserDefaults.standard.string(forKey: "logLevel").flatMap(LogLevel.init(rawValue:)) ?? .info
        logLevel = saved
        isLoggingEnabled = UserDefaults.standard.bool(forKey: "isLoggingEnabled")
        if UserDefaults.standard.object(forKey: "isLoggingEnabled") == nil {
            isLoggingEnabled = true
            UserDefaults.standard.set(true, forKey: "isLoggingEnabled")
        }
    }

    func setLoggingEnabled(_ enabled: Bool) {
        isLoggingEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "isLoggingEnabled")
        info("日志已\(enabled ? "启用" : "禁用")")
    }

    func setLogLevel(_ level: LogLevel) {
        logLevel = level
        UserDefaults.standard.set(level.rawValue, forKey: "logLevel")
        info("日志级别已设置为: \(level.rawValue)")
    }

    private func shouldLog(_ level: LogLevel) -> Bool {
        switch level {
        case .debug: return logLevel == .debug
        case .info: return logLevel == .debug || logLevel == .info
        case .warning: return logLevel == .debug || logLevel == .info || logLevel == .warning
        case .error: return true
        }
    }

    func debug(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(message, level: .debug, file: file, function: function, line: line)
    }

    func info(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(message, level: .info, file: file, function: function, line: line)
    }

    func warning(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(message, level: .warning, file: file, function: function, line: line)
    }

    func error(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(message, level: .error, file: file, function: function, line: line)
    }

    private func log(_ message: String, level: LogLevel, file: String, function: String, line: Int) {
        guard isLoggingEnabled, shouldLog(level) else { return }

        let formattedMessage = "[\(level.rawValue)] \(message)"

        // 使用 os_log 记录
        let osLogType: OSLogType
        switch level {
        case .debug: osLogType = .debug
        case .info: osLogType = .info
        case .warning: osLogType = .default
        case .error: osLogType = .error
        }

        os_log("%{public}@", log: logger, type: osLogType, formattedMessage)

        // 同时写入文件日志
        writeToFile(formattedMessage)
    }

    private func writeToFile(_ message: String) {
        DispatchQueue.global(qos: .utility).async {
            let logsPath = (FileManager.default.homeDirectoryForCurrentUser.path as NSString).appendingPathComponent("Library/Logs/DisplaySnooze")

            // 创建日志目录
            try? FileManager.default.createDirectory(atPath: logsPath, withIntermediateDirectories: true)

            // 今天的日志文件
            let dateFormatter = DateFormatter()
            dateFormatter.dateFormat = "yyyy-MM-dd"
            let logFileName = "\(dateFormatter.string(from: Date())).log"
            let logFilePath = (logsPath as NSString).appendingPathComponent(logFileName)

            // 追加日志
            if let fileHandle = FileHandle(forWritingAtPath: logFilePath) {
                fileHandle.seekToEndOfFile()
                let timestamp = ISO8601DateFormatter().string(from: Date())
                let logLine = "[\(timestamp)] \(message)\n"
                if let data = logLine.data(using: .utf8) {
                    fileHandle.write(data)
                    fileHandle.synchronizeFile()  // 确保数据写入磁盘
                }
                fileHandle.closeFile()
            } else {
                // 创建新文件
                let timestamp = ISO8601DateFormatter().string(from: Date())
                let logLine = "[\(timestamp)] \(message)\n"
                if let data = logLine.data(using: .utf8) {
                    try? data.write(to: URL(fileURLWithPath: logFilePath))
                }
            }
        }
    }

    /// 获取日志内容
    func getLogContent(for date: Date = Date()) -> String? {
        let logsPath = ((FileManager.default.homeDirectoryForCurrentUser.path as NSString).appendingPathComponent("Library/Logs/DisplaySnooze") as NSString)

        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let logFileName = "\(dateFormatter.string(from: date)).log"
        let logFilePath = logsPath.appendingPathComponent(logFileName)

        return try? String(contentsOfFile: logFilePath)
    }

    /// 清理所有日志文件
    func cleanAllLogs() {
        let logsPath = ((FileManager.default.homeDirectoryForCurrentUser.path as NSString).appendingPathComponent("Library/Logs/DisplaySnooze") as NSString)

        if let files = try? FileManager.default.contentsOfDirectory(atPath: logsPath as String) {
            for file in files {
                if file.hasSuffix(".log") {
                    let filePath = logsPath.appendingPathComponent(file)
                    try? FileManager.default.removeItem(atPath: filePath)
                    // 使用 print 避免日志循环
                    print("已删除日志: \(file)")
                }
            }
        }
    }

    /// 清理旧日志（保留7天）
    func cleanOldLogs(retentionDays: Int = 7) {
        let logsPath = (FileManager.default.homeDirectoryForCurrentUser.path as NSString)
            .appendingPathComponent("Library/Logs/DisplaySnooze")

        guard let files = try? FileManager.default.contentsOfDirectory(atPath: logsPath) else { return }

        let cutoff = Calendar.current.date(byAdding: .day, value: -retentionDays, to: Date()) ?? Date()
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"

        for file in files where file.hasSuffix(".log") {
            let stem = (file as NSString).deletingPathExtension
            guard let fileDate = dateFormatter.date(from: stem), fileDate < cutoff else { continue }
            let filePath = (logsPath as NSString).appendingPathComponent(file)
            try? FileManager.default.removeItem(atPath: filePath)
            print("已删除旧日志: \(file)")
        }
    }
}
