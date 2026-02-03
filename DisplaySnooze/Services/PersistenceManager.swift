import Foundation

/// 持久化管理器 - 保存和读取用户配置
class PersistenceManager {
    static let shared = PersistenceManager()

    private let userDefaults: UserDefaults
    private let configKey = "appConfiguration"
    private let screenTimeoutsKey = "screenTimeouts"
    private let whitelistKey = "mediaWhitelist"

    private init() {
        // 使用 App Group 方便未来扩展
        userDefaults = UserDefaults(suiteName: "group.com.displaysnooze.app") ?? .standard
    }

    // MARK: - Configuration

    func saveConfiguration(_ config: AppConfiguration) {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(config)
            userDefaults.set(data, forKey: configKey)
            userDefaults.synchronize()
            Logger.shared.info("配置已保存")
        } catch {
            Logger.shared.error("保存配置失败: \(error.localizedDescription)")
        }
    }

    func loadConfiguration() -> AppConfiguration {
        guard let data = userDefaults.data(forKey: configKey) else {
            Logger.shared.info("未找到已保存的配置，使用默认配置")
            return AppConfiguration()
        }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let config = try decoder.decode(AppConfiguration.self, from: data)
            Logger.shared.info("已加载已保存的配置")
            return config
        } catch {
            Logger.shared.error("加载配置失败: \(error.localizedDescription)，使用默认配置")
            return AppConfiguration()
        }
    }

    // MARK: - Screen Timeouts

    func saveScreenTimeouts(_ timeouts: [String: TimeInterval]) {
        userDefaults.set(timeouts, forKey: screenTimeoutsKey)
        userDefaults.synchronize()
        Logger.shared.info("屏幕超时配置已保存")
    }

    func loadScreenTimeouts() -> [String: TimeInterval] {
        let timeouts = userDefaults.dictionary(forKey: screenTimeoutsKey) as? [String: TimeInterval]
        return timeouts ?? [:]
    }

    // MARK: - Media Whitelist

    func saveWhitelist(_ whitelist: [MediaApp]) {
        do {
            let encoder = JSONEncoder()
            let data = try encoder.encode(whitelist)
            userDefaults.set(data, forKey: whitelistKey)
            userDefaults.synchronize()
            Logger.shared.info("媒体白名单已保存，共 \(whitelist.count) 个应用")
        } catch {
            Logger.shared.error("保存媒体白名单失败: \(error.localizedDescription)")
        }
    }

    func loadWhitelist() -> [MediaApp] {
        guard let data = userDefaults.data(forKey: whitelistKey) else {
            Logger.shared.info("未找到已保存的媒体白名单，使用默认白名单")
            return MediaApp.defaultWhitelist
        }

        do {
            let decoder = JSONDecoder()
            let whitelist = try decoder.decode([MediaApp].self, from: data)
            Logger.shared.info("已加载已保存的媒体白名单，共 \(whitelist.count) 个应用")
            return whitelist
        } catch {
            Logger.shared.error("加载媒体白名单失败: \(error.localizedDescription)，使用默认白名单")
            return MediaApp.defaultWhitelist
        }
    }

    // MARK: - Clear Data

    func clearAllData() {
        userDefaults.removeObject(forKey: configKey)
        userDefaults.removeObject(forKey: screenTimeoutsKey)
        userDefaults.removeObject(forKey: whitelistKey)
        userDefaults.synchronize()
        Logger.shared.info("已清除所有用户数据")
    }
}
