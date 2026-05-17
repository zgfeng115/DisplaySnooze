import SwiftUI
import Foundation

#if canImport(ServiceManagement)
import ServiceManagement
#endif

struct SettingsView: View {
    @StateObject private var viewModel = SettingsViewModel()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationSplitView {
            // 侧边栏
            List(SettingsViewModel.SettingsTab.allCases, selection: $viewModel.selectedTab) { tab in
                Label(tab.rawValue, systemImage: tab.icon)
                    .tag(tab)
            }
            .navigationSplitViewColumnWidth(min: 120, ideal: 150)
        } detail: {
            // 详情面板
            VStack(spacing: 0) {
                // 内容区域
                ScrollView {
                    Group {
                        switch viewModel.selectedTab {
                        case .displays:
                            DisplaySettingsView()
                                .environmentObject(viewModel)
                        case .detection:
                            DetectionSettingsView()
                                .environmentObject(viewModel)
                        case .media:
                            MediaSettingsView()
                                .environmentObject(viewModel)
                        case .notifications:
                            NotificationSettingsView()
                                .environmentObject(viewModel)
                        case .general:
                            GeneralSettingsView()
                                .environmentObject(viewModel)
                        }
                    }
                    .frame(minWidth: 400, minHeight: 300)
                    .padding(.top)
                }

                // 底部工具栏 - 包含关闭按钮和版本信息
                Divider()

                HStack {
                    // 版本信息
                    HStack(spacing: 4) {
                        Text("DisplaySnooze")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(AppVersion.shared.versionString)
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text("Build \(AppVersion.shared.build)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    // 关闭按钮
                    Button {
                        dismiss()
                        // 关闭窗口
                        if let window = NSApp.keyWindow {
                            window.close()
                        }
                    } label: {
                        Text("关闭")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                .padding(8)
                .background(Color(nsColor: .controlBackgroundColor))
            }
        }
        .frame(minWidth: 600, minHeight: 400)
        .onDisappear {
            viewModel.saveConfiguration()
        }
    }
}

// MARK: - Display Settings

struct DisplaySettingsView: View {
    @EnvironmentObject var viewModel: SettingsViewModel
    private let screenController = ScreenController.shared

    var body: some View {
        Form {
            Section {
                ForEach(screenController.screenStates) { screen in
                    ScreenSettingsRow(screen: screen, viewModel: viewModel)
                }
            } header: {
                Text("显示器设置")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("显示器")
    }
}

struct ScreenSettingsRow: View {
    let screen: ScreenState
    @ObservedObject var viewModel: SettingsViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(screen.name)
                .font(.headline)

            HStack {
                Text("超时时间:")
                    .frame(width: 80, alignment: .leading)

                Picker("", selection: Binding(
                    get: { viewModel.getScreenTimeout(screen.id) },
                    set: { newValue in viewModel.setScreenTimeout(screen.id, timeout: newValue) }
                )) {
                    Text("1 分钟").tag(60.0)
                    Text("3 分钟").tag(180.0)
                    Text("5 分钟").tag(300.0)
                    Text("10 分钟").tag(600.0)
                    Text("15 分钟").tag(900.0)
                    Text("30 分钟").tag(1800.0)
                    Text("1 小时").tag(3600.0)
                }
                .pickerStyle(.menu)
                .frame(width: 150)
            }

            HStack {
                Text("唤醒方式:")
                    .frame(width: 80, alignment: .leading)

                Picker("", selection: Binding(
                    get: { viewModel.configuration.wakeMode },
                    set: { newValue in
                        viewModel.configuration.wakeMode = newValue
                        viewModel.saveConfiguration()
                    }
                )) {
                    ForEach(AppConfiguration.WakeMode.allCases, id: \.self) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.radioGroup)
            }

            Toggle("启用自动休眠", isOn: Binding(
                get: { screen.isEnabled },
                set: { _ in viewModel.toggleScreenEnabled(screen.id) }
            ))
        }
        .padding(.vertical, 8)
    }
}

// MARK: - Detection Settings

struct DetectionSettingsView: View {
    @EnvironmentObject var viewModel: SettingsViewModel

    var body: some View {
        Form {
            Section {
                Picker("检测模式", selection: $viewModel.configuration.detectionMode) {
                    ForEach(AppConfiguration.DetectionMode.allCases, id: \.self) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.radioGroup)

                Text("选择如何检测屏幕是否处于活跃状态")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } header: {
                Text("活动检测")
            }

            Section {
                HStack {
                    Text("前置待机时长")
                        .frame(width: 100, alignment: .leading)

                    Picker("", selection: $viewModel.configuration.preIdleDuration) {
                        Text("5 秒").tag(5.0)
                        Text("10 秒").tag(10.0)
                        Text("15 秒").tag(15.0)
                        Text("30 秒").tag(30.0)
                    }
                    .pickerStyle(.menu)
                    .frame(width: 120)
                }

                Text("屏幕闲置多久后才开始启动熄屏倒计时。前置待机期间每10秒检查一次，减少资源消耗。")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } header: {
                Text("节能设置")
            }

            Section {
                Toggle("启用媒体应用检测", isOn: $viewModel.configuration.mediaDetectionEnabled)
                Toggle("仅在全屏时生效", isOn: $viewModel.configuration.mediaOnlyFullscreen)
            } header: {
                Text("智能检测")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("检测")
    }
}

// MARK: - Media Settings

struct MediaSettingsView: View {
    @EnvironmentObject var viewModel: SettingsViewModel
    @State private var showingAddAppSheet = false
    @State private var newAppName = ""
    @State private var newBundleId = ""
    @State private var selectedAppType: MediaApp.AppType = .videoPlayer

    var body: some View {
        Form {
            Section {
                ForEach(viewModel.mediaWhitelist) { app in
                    HStack {
                        Toggle("", isOn: Binding(
                            get: { app.isEnabled },
                            set: { _ in
                                viewModel.toggleMediaApp(app)
                            }
                        ))
                        .toggleStyle(.switch)

                        VStack(alignment: .leading) {
                            Text(app.appName)
                                .font(.body)
                            Text(app.bundleIdentifier)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Button {
                            viewModel.removeMediaApp(app)
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                        .foregroundColor(.red)
                    }
                }
            } header: {
                Text("媒体应用白名单")
            } footer: {
                Text("这些应用在前台运行时将保持屏幕唤醒")
                    .font(.caption)
            }

            Section {
                Button {
                    showingAddAppSheet = true
                } label: {
                    Label("添加自定义应用", systemImage: "plus")
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("媒体")
        .sheet(isPresented: $showingAddAppSheet) {
            AddMediaAppSheet(
                appName: $newAppName,
                bundleId: $newBundleId,
                appType: $selectedAppType,
                isPresented: $showingAddAppSheet
            ) {
                viewModel.addCustomMediaApp(
                    bundleId: newBundleId,
                    appName: newAppName.isEmpty ? newBundleId : newAppName,
                    type: selectedAppType
                )
                newAppName = ""
                newBundleId = ""
                selectedAppType = .videoPlayer
            }
        }
    }
}

// MARK: - Add Media App Sheet

struct AddMediaAppSheet: View {
    @Binding var appName: String
    @Binding var bundleId: String
    @Binding var appType: MediaApp.AppType
    @Binding var isPresented: Bool
    let onAdd: () -> Void

    @State private var selectedInstalledApp: InstalledAppInfo?
    @State private var allInstalledApps: [InstalledAppInfo] = []
    @State private var filteredApps: [InstalledAppInfo] = []
    @State private var isLoading = true
    @State private var searchText = ""

    var body: some View {
        VStack(spacing: 16) {
            // 标题
            Text("选择应用")
                .font(.headline)

            // 搜索框
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField("搜索应用名称", text: $searchText)
                    .textFieldStyle(.plain)
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(8)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(8)

            // 应用列表
            if isLoading {
                VStack {
                    ProgressView()
                    Text("正在扫描应用...")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if filteredApps.isEmpty {
                VStack {
                    Image(systemName: "app.dashed")
                        .font(.system(size: 48))
                        .foregroundColor(.secondary)
                    Text("未找到应用")
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(filteredApps, id: \.bundleIdentifier) { app in
                            AppRow(app: app, isSelected: selectedInstalledApp?.bundleIdentifier == app.bundleIdentifier)
                                .onTapGesture {
                                    selectedInstalledApp = app
                                    appName = app.appName
                                    bundleId = app.bundleIdentifier
                                    // 根据应用名自动判断类型
                                    appType = inferAppType(from: app.appName)
                                }
                            Divider()
                        }
                    }
                }
            }

            // 底部按钮
            HStack(spacing: 12) {
                Button("取消") {
                    isPresented = false
                }
                .buttonStyle(.bordered)

                Spacer()

                Button("添加") {
                    onAdd()
                    isPresented = false
                }
                .buttonStyle(.borderedProminent)
                .disabled(selectedInstalledApp == nil)
            }
        }
        .frame(width: 500, height: 500)
        .padding()
        .onAppear {
            loadInstalledApps()
        }
        .onChange(of: searchText) { _, newValue in
            filterApps()
        }
    }

    /// 根据应用名推断应用类型
    private func inferAppType(from name: String) -> MediaApp.AppType {
        let lowercased = name.lowercased()

        // 会议软件
        if lowercased.contains("meeting") || lowercased.contains("会议") ||
           lowercased.contains("zoom") || lowercased.contains("teams") ||
           lowercased.contains("腾讯会议") {
            return .meeting
        }

        // 浏览器
        if lowercased.contains("browser") || lowercased.contains("chrome") ||
           lowercased.contains("safari") || lowercased.contains("edge") ||
           lowercased.contains("firefox") || lowercased.contains("浏览器") ||
           lowercased.contains("arc") {
            return .browser
        }

        // 音乐播放器
        if lowercased.contains("music") || lowercased.contains("spotify") ||
           lowercased.contains("qq音乐") || lowercased.contains("网易云音乐") ||
           lowercased.contains("酷狗") || lowercased.contains("音乐") {
            return .musicPlayer
        }

        // 默认为视频播放器
        return .videoPlayer
    }

    /// 加载已安装的应用列表
    private func loadInstalledApps() {
        isLoading = true
        DispatchQueue.global(qos: .userInitiated).async {
            let apps = self.fetchAllInstalledApps()
            DispatchQueue.main.async {
                self.allInstalledApps = apps
                self.filteredApps = apps
                self.isLoading = false
            }
        }
    }

    /// 使用 Spotlight 搜索所有已安装的应用
    private func fetchAllInstalledApps() -> [InstalledAppInfo] {
        var apps: [InstalledAppInfo] = []
        var seenBundleIds = Set<String>()

        // 使用 mdfind 搜索所有 .app 文件
        let task = Process()
        task.launchPath = "/usr/bin/mdfind"
        task.arguments = ["kMDItemKind == 'Application'"]

        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = Pipe()

        do {
            try task.run()
            task.waitUntilExit()

            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            if let output = String(data: data, encoding: .utf8) {
                let lines = output.split(separator: "\n")
                for line in lines {
                    let appPath = line.trimmingCharacters(in: .whitespaces)
                    guard appPath.hasSuffix(".app") else { continue }

                    let appName = URL(fileURLWithPath: appPath).deletingPathExtension().lastPathComponent

                    // 获取 Bundle ID
                    if let bundleId = getBundleID(from: appPath) {
                        // 去重
                        if !seenBundleIds.contains(bundleId) {
                            seenBundleIds.insert(bundleId)
                            apps.append(InstalledAppInfo(
                                bundleIdentifier: bundleId,
                                appName: appName
                            ))
                        }
                    }
                }
            }
        } catch {
            Logger.shared.error("搜索应用失败: \(error.localizedDescription)")
        }

        return apps.sorted { $0.appName.localizedCompare($1.appName) == .orderedAscending }
    }

    /// 从应用路径获取 Bundle ID
    private func getBundleID(from appPath: String) -> String? {
        let plistPath = (appPath as NSString).appendingPathComponent("Contents/Info.plist")

        guard let dict = NSDictionary(contentsOfFile: plistPath),
              let bundleId = dict[kCFBundleIdentifierKey as String] as? String else {
            return nil
        }

        return bundleId
    }

    /// 根据搜索文本过滤应用
    private func filterApps() {
        if searchText.isEmpty {
            filteredApps = allInstalledApps
        } else {
            filteredApps = allInstalledApps.filter {
                $0.appName.localizedCaseInsensitiveContains(searchText) ||
                $0.bundleIdentifier.localizedCaseInsensitiveContains(searchText)
            }
        }
    }
}

/// 应用列表行
struct AppRow: View {
    let app: InstalledAppInfo
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 12) {
            // 应用图标
            if let icon = getAppIcon() {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: 32, height: 32)
            } else {
                Image(systemName: "app")
                    .font(.system(size: 24))
                    .foregroundColor(.secondary)
                    .frame(width: 32, height: 32)
            }

            // 应用信息
            VStack(alignment: .leading, spacing: 2) {
                Text(app.appName)
                    .font(.body)
                Text(app.bundleIdentifier)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            if isSelected {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.accentColor)
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(isSelected ? Color.accentColor.opacity(0.1) : Color.clear)
    }

    /// 获取应用图标
    private func getAppIcon() -> NSImage? {
        if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.bundleIdentifier) {
            return NSWorkspace.shared.icon(forFile: appURL.path)
        }
        return nil
    }
}

struct InstalledAppInfo: Hashable {
    let bundleIdentifier: String
    let appName: String
}

// MARK: - Notification Settings

struct NotificationSettingsView: View {
    @EnvironmentObject var viewModel: SettingsViewModel

    var body: some View {
        Form {
            Section {
                Toggle("显示通知", isOn: $viewModel.configuration.showNotifications)
                Toggle("屏幕即将熄灭时提醒", isOn: $viewModel.configuration.notifyBeforeSleep)
            } header: {
                Text("通知设置")
            }

            Section {
                Toggle("启用日志", isOn: Binding(
                    get: { Logger.shared.isLoggingEnabled },
                    set: { Logger.shared.setLoggingEnabled($0) }
                ))
            } header: {
                Text("日志")
            } footer: {
                Text("启用日志会记录程序运行信息，便于排查问题")
                    .font(.caption)
            }

            Section {
                Button {
                    openLogsFolder()
                } label: {
                    Label("查看日志...", systemImage: "doc.text")
                }

                Button {
                    Logger.shared.cleanOldLogs()
                } label: {
                    Label("清理旧日志", systemImage: "trash")
                }
            } header: {
                Text("日志管理")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("通知")
    }

    /// 打开日志文件夹
    private func openLogsFolder() {
        let logDirectory = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first?
            .appendingPathComponent("Logs/DisplaySnooze")

        if let logDir = logDirectory {
            NSWorkspace.shared.activateFileViewerSelecting([logDir])
        }
    }
}

// MARK: - General Settings

struct GeneralSettingsView: View {
    @EnvironmentObject var viewModel: SettingsViewModel
    @StateObject private var permissionManager = PermissionManager.shared
    @State private var showingPermissionGuide = false

    var body: some View {
        Form {
            Section {
                Toggle("开机自动启动", isOn: Binding(
                    get: { viewModel.configuration.launchAtLogin },
                    set: { newValue in
                        viewModel.setLaunchAtLogin(newValue)
                    }
                ))
            } header: {
                Text("启动选项")
            }

            Section {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("权限状态")
                                .font(.headline)
                            Text("检查和管理应用权限")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Button {
                            showingPermissionGuide = true
                        } label: {
                            Label("查看权限", systemImage: "hand.raised.fill")
                        }
                        .buttonStyle(.bordered)
                    }

                    // 权限状态指示器
                    HStack(spacing: 16) {
                        PermissionStatusIndicator(
                            name: "辅助功能",
                            isGranted: permissionManager.permissionStatus.accessibility == .granted
                        )

                        PermissionStatusIndicator(
                            name: "通知",
                            isGranted: permissionManager.permissionStatus.notifications != .denied
                        )
                    }
                }
            } header: {
                Text("权限设置")
            }

            Section {
                HStack {
                    Button {
                        if let url = viewModel.exportConfiguration() {
                            NSWorkspace.shared.activateFileViewerSelecting([url])
                        }
                    } label: {
                        Label("导出配置...", systemImage: "square.and.arrow.up")
                    }

                    Button {
                        let panel = NSOpenPanel()
                        panel.allowedContentTypes = [.json]
                        panel.allowsMultipleSelection = false

                        if panel.runModal() == .OK, let url = panel.url {
                            _ = viewModel.importConfiguration(from: url)
                        }
                    } label: {
                        Label("导入配置...", systemImage: "square.and.arrow.down")
                    }
                }
            } header: {
                Text("配置管理")
            }

            Section {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("亮度测试")
                                .font(.headline)
                            Text("点击测试按钮后，所有屏幕亮度将设为0。有任何输入（鼠标/键盘）时自动恢复。")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Button {
                            BrightnessController.shared.enterTestMode()
                        } label: {
                            Label("开始测试", systemImage: "moon.fill")
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
            } header: {
                Text("功能测试")
            }

            Section {
                Button {
                    viewModel.resetConfiguration()
                } label: {
                    Label("重置为默认设置", systemImage: "arrow.counterclockwise")
                }
                .foregroundColor(.red)

                Button {
                    NSApp.terminate(nil)
                } label: {
                    Label("退出 DisplaySnooze", systemImage: "xmark.circle")
                }
            } header: {
                Text("其他")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("通用")
        .sheet(isPresented: $showingPermissionGuide) {
            PermissionGuideView()
        }
        .onAppear {
            permissionManager.refreshPermissions()
        }
    }
}

/// 权限状态指示器
struct PermissionStatusIndicator: View {
    let name: String
    let isGranted: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: isGranted ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundColor(isGranted ? .green : .red)
            Text(name)
                .font(.caption)
        }
    }
}

// MARK: - Preview

struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        SettingsView()
            .frame(width: 700, height: 500)
    }
}
