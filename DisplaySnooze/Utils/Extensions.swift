import Foundation
import UniformTypeIdentifiers

// 扩展 UTType 支持 JSON
extension UTType {
    static let json = UTType(filenameExtension: "json") ?? UTType.data
}

// 扩展 Bundle 获取应用信息
extension Bundle {
    var appName: String {
        return (infoDictionary?["CFBundleName"] as? String) ?? "DisplaySnooze"
    }

    var version: String {
        return (infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.0"
    }

    var build: String {
        return (infoDictionary?["CFBundleVersion"] as? String) ?? "1"
    }
}

// 扩展 Date 相对时间格式化
extension Date {
    func relativeTime() -> String {
        let seconds = Date().timeIntervalSince(self)

        if seconds < 60 {
            return "刚刚"
        } else if seconds < 3600 {
            let minutes = Int(seconds / 60)
            return "\(minutes)分钟前"
        } else if seconds < 86400 {
            let hours = Int(seconds / 3600)
            return "\(hours)小时前"
        } else {
            let days = Int(seconds / 86400)
            return "\(days)天前"
        }
    }
}

// 扩展 String 用于日志
extension String {
    func truncated(to length: Int, trailing: String = "...") -> String {
        if self.count <= length {
            return self
        }
        return String(self.prefix(length)) + trailing
    }
}
