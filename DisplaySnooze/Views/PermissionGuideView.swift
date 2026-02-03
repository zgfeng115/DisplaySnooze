import SwiftUI

/// 权限引导视图
struct PermissionGuideView: View {
    @ObservedObject var permissionManager: PermissionManager
    @Environment(\.dismiss) private var dismiss

    init() {
        self.permissionManager = PermissionManager.shared
    }

    var body: some View {
        VStack(spacing: 24) {
            // 标题
            VStack(spacing: 8) {
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 48))
                    .foregroundColor(.blue)

                Text("需要授权")
                    .font(.title)
                    .fontWeight(.bold)

                Text("DisplaySnooze 需要以下权限才能正常工作")
                    .font(.body)
                    .foregroundColor(.secondary)
            }

            // 权限列表
            VStack(spacing: 16) {
                PermissionRow(
                    icon: "hand.raised.fill",
                    title: "辅助功能",
                    description: "监听鼠标和键盘活动，检测屏幕闲置状态",
                    status: permissionManager.permissionStatus.accessibility,
                    action: {
                        permissionManager.openAccessibilitySettings()
                    }
                )

                PermissionRow(
                    icon: "bell.fill",
                    title: "通知",
                    description: "屏幕即将熄灭时提醒（可选）",
                    status: permissionManager.permissionStatus.notifications,
                    action: {
                        permissionManager.openNotificationsSettings()
                    }
                )
            }

            Spacer()

            // 重要提示
            if !permissionManager.permissionStatus.isComplete {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle.fill")
                        .foregroundColor(.orange)
                    Text("授权后可能需要重启应用才能生效")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal)
            }

            // 底部按钮
            VStack(spacing: 12) {
                Button {
                    permissionManager.refreshPermissions()
                } label: {
                    Label("刷新权限状态", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)

                Button {
                    restartApp()
                } label: {
                    Label("重启应用", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)

                Button {
                    dismiss()
                } label: {
                    Text("稍后设置")
                }
                .buttonStyle(.bordered)

                if permissionManager.permissionStatus.isComplete {
                    Button {
                        dismiss()
                    } label: {
                        Text("完成")
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .padding(32)
        .frame(width: 500, height: 550)
        .onAppear {
            permissionManager.refreshPermissions()
        }
    }

    private func restartApp() {
        let task = Process()
        task.launchPath = "/bin/sh"
        task.arguments = [
            "-c",
            "sleep 1 && open \"\(Bundle.main.bundlePath)\""
        ]
        task.launch()
        NSApplication.shared.terminate(nil)
    }
}

/// 权限行视图
struct PermissionRow: View {
    let icon: String
    let title: String
    let description: String
    let status: PermissionStatus.PermissionState
    let action: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            // 图标
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(statusColor)
                .frame(width: 32)

            // 信息
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)

                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            // 状态和操作
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: statusIcon)
                        .font(.caption)
                    Text(statusText)
                        .font(.caption)
                }
                .foregroundColor(statusColor)

                Button("打开设置") {
                    action()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.gray.opacity(0.1))
        )
    }

    private var statusColor: Color {
        switch status {
        case .granted:
            return .green
        case .denied:
            return .red
        case .notDetermined:
            return .orange
        }
    }

    private var statusIcon: String {
        switch status {
        case .granted:
            return "checkmark.circle.fill"
        case .denied:
            return "xmark.circle.fill"
        case .notDetermined:
            return "questionmark.circle.fill"
        }
    }

    private var statusText: String {
        switch status {
        case .granted:
            return "已授权"
        case .denied:
            return "未授权"
        case .notDetermined:
            return "未设置"
        }
    }
}
