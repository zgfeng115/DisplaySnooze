import SwiftUI

struct MenuBarView: View {
    @StateObject private var viewModel = MenuBarViewModel()

    var body: some View {
        VStack(spacing: 0) {
            // 头部
            header

            Divider()

            // 屏幕列表
            if viewModel.screenStates.isEmpty {
                emptyState
            } else {
                screenList
            }

            Divider()

            // 快速操作
            quickActions

            Divider()

            // 底部操作
            footer
        }
        .padding()
        .frame(width: 320, height: 400)
        .onAppear {
            viewModel.checkTemporaryAwake()
        }
    }

    private func openSettings() {
        (NSApp.delegate as? AppDelegate)?.openSettingsWindow()
    }

    // MARK: - Header

    private var header: some View {
        HStack {
            Text("DisplaySnooze")
                .font(.headline)

            Spacer()

            Button(action: {
                NSApp.activate(ignoringOtherApps: true)
                viewModel.wakeAllScreens()
            }) {
                Label("全部唤醒", systemImage: "power")
                    .font(.caption)
            }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 8)
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "display")
                .font(.system(size: 48))
                .foregroundColor(.secondary)

            Text("未检测到显示器")
                .font(.headline)
                .foregroundColor(.secondary)

            Text("请确保显示器已正确连接")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Screen List

    private var screenList: some View {
        ScrollView {
            VStack(spacing: 12) {
                ForEach(viewModel.screenStates) { screen in
                    ScreenStatusRow(screen: screen)
                        .environmentObject(viewModel)
                }
            }
            .padding(.vertical)
        }
    }

    // MARK: - Quick Actions

    private var quickActions: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("快速操作")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.horizontal)

            HStack(spacing: 8) {
                QuickActionButton(
                    icon: viewModel.isForcedAwakeAll ? "bolt.slash.fill" : "bolt.fill",
                    title: viewModel.isForcedAwakeAll ? "退出保持唤醒" : "保持唤醒",
                    isActive: viewModel.isForcedAwakeAll
                ) {
                    viewModel.toggleGlobalKeepAwake()
                }

                QuickActionButton(icon: "moon.fill", title: "立即熄灭") {
                    viewModel.sleepAllScreens()
                }

                QuickActionButton(icon: "sun.max.fill", title: "全部唤醒") {
                    viewModel.wakeAllScreens()
                }
            }
            .padding(.horizontal)
        }
        .padding(.vertical, 8)
    }

    // MARK: - Footer

    private var footer: some View {
        VStack(spacing: 0) {
            Button {
                openSettings()
            } label: {
                HStack {
                    Image(systemName: "gearshape")
                    Text("设置...")
                    Spacer()
                }
                .padding(.vertical, 4)
            }
            .buttonStyle(.plain)

            Divider()

            Button {
                NSApp.terminate(nil)
            } label: {
                HStack {
                    Image(systemName: "xmark.circle")
                    Text("退出 DisplaySnooze")
                    Spacer()
                }
                .padding(.vertical, 4)
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Quick Action Button

struct QuickActionButton: View {
    let icon: String
    let title: String
    var isActive: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: {
            NSApp.activate(ignoringOtherApps: true)
            action()
        }) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.title3)
                Text(title)
                    .font(.caption2)
                    .lineLimit(1)
                    .fixedSize()
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isActive ? Color.orange.opacity(0.2) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(isActive ? Color.orange : Color.gray.opacity(0.3), lineWidth: isActive ? 2 : 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Preview

struct MenuBarView_Previews: PreviewProvider {
    static var previews: some View {
        MenuBarView()
            .frame(width: 320, height: 400)
    }
}
