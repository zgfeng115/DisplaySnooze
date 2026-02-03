import Foundation
import SwiftUI

#if canImport(ServiceManagement)
import ServiceManagement
#endif

/// 设置视图模型
class SettingsViewModel: ObservableObject {
    @Published var configuration: AppConfiguration
    @Published var selectedTab: SettingsTab = .displays
    @Published var screenTimeouts: [String: TimeInterval] = [:]
    @Published var mediaWhitelist: [MediaApp] = []

    private let persistence = PersistenceManager.shared
    private let activityDetector = ActivityDetector.shared
    private let screenController = ScreenController.shared
    private let mediaDetector = MediaDetector.shared
    private let notificationManager = NotificationManager.shared

    enum SettingsTab: String, CaseIterable, Identifiable {
        case displays = "显示器"
        case detection = "检测"
        case media = "媒体"
        case notifications = "通知"
        case general = "通用"

        var id: String { rawValue }

        var icon: String {
            switch self {
            case .displays: return "display"
            case .detection: return "magnifyingglass"
            case .media: return "play.rectangle"
            case .notifications: return "bell"
            case .general: return "gearshape"
            }
        }
    }

    init() {
        // 加载配置
        self.configuration = persistence.loadConfiguration()
        self.screenTimeouts = persistence.loadScreenTimeouts()
        self.mediaWhitelist = persistence.loadWhitelist()

        // 应用配置到各个服务
        applyConfiguration()
    }

    // MARK: - Configuration Management

    func saveConfiguration() {
        persistence.saveConfiguration(configuration)
        applyConfiguration()
    }

    func resetConfiguration() {
        configuration = AppConfiguration()
        saveConfiguration()
    }

    private func applyConfiguration() {
        activityDetector.updateConfiguration(configuration)
        mediaDetector.updateConfiguration(configuration)
        notificationManager.updateConfiguration(configuration)
    }

    // MARK: - Screen Timeouts

    func getScreenTimeout(_ screenId: String) -> TimeInterval {
        return screenTimeouts[screenId] ?? 300 // 默认5分钟
    }

    func setScreenTimeout(_ screenId: String, timeout: TimeInterval) {
        screenTimeouts[screenId] = timeout
        screenController.setScreenTimeout(screenId, timeout: timeout)
        persistence.saveScreenTimeouts(screenTimeouts)
    }

    // MARK: - Media Whitelist

    func toggleMediaApp(_ app: MediaApp) {
        if let index = mediaWhitelist.firstIndex(where: { $0.id == app.id }) {
            mediaWhitelist[index].isEnabled.toggle()
            mediaDetector.updateWhitelist(mediaWhitelist)
            persistence.saveWhitelist(mediaWhitelist)
        }
    }

    func addCustomMediaApp(bundleId: String, appName: String, type: MediaApp.AppType) {
        let newApp = MediaApp(
            id: UUID().uuidString,
            bundleIdentifier: bundleId,
            appName: appName,
            appType: type,
            isEnabled: true
        )
        mediaWhitelist.append(newApp)
        mediaDetector.updateWhitelist(mediaWhitelist)
        persistence.saveWhitelist(mediaWhitelist)
    }

    func removeMediaApp(_ app: MediaApp) {
        mediaWhitelist.removeAll { $0.id == app.id }
        mediaDetector.updateWhitelist(mediaWhitelist)
        persistence.saveWhitelist(mediaWhitelist)
    }

    // MARK: - Login Item

    func setLaunchAtLogin(_ enabled: Bool) {
        configuration.launchAtLogin = enabled

        #if canImport(ServiceManagement)
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                    Logger.shared.info("已启用开机登录")
                } else {
                    try SMAppService.mainApp.unregister()
                    Logger.shared.info("已禁用开机登录")
                }
            } catch {
                Logger.shared.error("设置开机登录失败: \(error.localizedDescription)")
            }
        }
        #endif
    }

    // MARK: - Export/Import

    func exportConfiguration() -> URL? {
        var resultURL: URL?
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .prettyPrinted

            let exportData = ExportData(
                configuration: configuration,
                screenTimeouts: screenTimeouts,
                mediaWhitelist: mediaWhitelist
            )

            let data = try encoder.encode(exportData)

            // 确保在主线程运行 NSSavePanel
            DispatchQueue.main.async {
                let savePanel = NSSavePanel()
                savePanel.allowedContentTypes = [.json]
                savePanel.nameFieldStringValue = "DisplaySnooze_Configuration_\(Date().timeIntervalSince1970).json"

                if savePanel.runModal() == .OK, let url = savePanel.url {
                    do {
                        try data.write(to: url)
                        Logger.shared.info("配置已导出到: \(url.path)")
                        resultURL = url
                    } catch {
                        Logger.shared.error("写入配置文件失败: \(error.localizedDescription)")
                    }
                }
            }
        } catch {
            Logger.shared.error("导出配置失败: \(error.localizedDescription)")
        }
        return resultURL
    }

    func importConfiguration(from url: URL) -> Bool {
        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            let importData = try decoder.decode(ExportData.self, from: data)

            configuration = importData.configuration
            screenTimeouts = importData.screenTimeouts
            mediaWhitelist = importData.mediaWhitelist

            saveConfiguration()
            screenController.rebuildScreenStates()

            Logger.shared.info("配置已从文件导入")
            return true
        } catch {
            Logger.shared.error("导入配置失败: \(error.localizedDescription)")
            return false
        }
    }

    func importConfigurationFromFile() -> Bool {
        var success = false
        let semaphore = DispatchSemaphore(value: 0)

        DispatchQueue.main.async {
            let panel = NSOpenPanel()
            panel.allowedContentTypes = [.json]
            panel.allowsMultipleSelection = false

            if panel.runModal() == .OK, let url = panel.url {
                success = self.importConfiguration(from: url)
            }
            semaphore.signal()
        }

        semaphore.wait()
        return success
    }

    // MARK: - Types

    private struct ExportData: Codable {
        let configuration: AppConfiguration
        let screenTimeouts: [String: TimeInterval]
        let mediaWhitelist: [MediaApp]
    }
}
