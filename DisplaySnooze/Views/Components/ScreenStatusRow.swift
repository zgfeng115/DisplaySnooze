import SwiftUI

struct ScreenStatusRow: View {
    let screen: ScreenState
    @EnvironmentObject var viewModel: MenuBarViewModel

    var body: some View {
        HStack(spacing: 12) {
            // 状态图标
            statusIcon

            // 屏幕信息
            screenInfo
                .frame(maxWidth: .infinity, alignment: .leading)

            // 启用开关
            Toggle("", isOn: Binding(
                get: { screen.isEnabled },
                set: { _ in viewModel.toggleScreenEnabled(screen.id) }
            ))
            .toggleStyle(.switch)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(statusColor.opacity(0.1))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(statusColor, lineWidth: 1)
        )
    }

    // MARK: - Status Icon

    private var statusIcon: some View {
        ZStack {
            Circle()
                .fill(statusColor)
                .frame(width: 32, height: 32)

            Image(systemName: iconName)
                .font(.system(size: 14))
                .foregroundColor(.white)
        }
    }

    private var statusColor: Color {
        if !screen.isEnabled {
            return .gray
        }
        if screen.isForcedAwake {
            return .blue
        }
        if !screen.isActive {
            return .red
        }
        if screen.isAboutToSleep {
            return .orange
        }
        let progress = screen.idleTime / screen.idleTimeout
        if progress > 0.7 {
            return .yellow
        }
        return .green
    }

    private var iconName: String {
        if !screen.isEnabled {
            return "display.slash"
        }
        if screen.isForcedAwake {
            return "lock.fill"
        }
        if !screen.isActive {
            return "display"
        }
        return "display"
    }

    // MARK: - Screen Info

    private var screenInfo: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(screen.name)
                .font(.headline)

            HStack(spacing: 8) {
                Label(statusText, systemImage: statusIconName)
                    .font(.caption)
                    .foregroundColor(statusColor)

                Spacer()

                if screen.isEnabled && screen.isActive && !screen.isForcedAwake {
                    Text(viewModel.formatRemainingTime(screen.remainingTime))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
    }

    private var statusText: String {
        if !screen.isEnabled {
            return "已禁用"
        }
        if screen.isForcedAwake {
            return "保持唤醒"
        }
        if !screen.isActive {
            return "已熄灭"
        }
        if screen.isAboutToSleep {
            return "即将熄灭"
        }
        return "闲置中"
    }

    private var statusIconName: String {
        if !screen.isEnabled {
            return "xmark.circle"
        }
        if screen.isForcedAwake {
            return "lock.fill"
        }
        if !screen.isActive {
            return "moon.zzz.fill"
        }
        if screen.isAboutToSleep {
            return "exclamationmark.triangle.fill"
        }
        return "clock"
    }
}

// MARK: - Preview

struct ScreenStatusRow_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            ScreenStatusRow(screen: ScreenState(
                id: "screen_0",
                name: "主显示器",
                screenNumber: 0,
                displayID: 0,
                idleTimeout: 300
            ))
            .environmentObject(MenuBarViewModel())
            .frame(width: 280)
            .padding()

            ScreenStatusRow(screen: {
                var state = ScreenState(
                    id: "screen_1",
                    name: "外接显示器",
                    screenNumber: 1,
                    displayID: 1,
                    idleTimeout: 300
                )
                state.lastActivityTime = Date().addingTimeInterval(-280)
                return state
            }())
            .environmentObject(MenuBarViewModel())
            .frame(width: 280)
            .padding()
        }
    }
}
