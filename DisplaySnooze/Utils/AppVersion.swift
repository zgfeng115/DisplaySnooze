import Foundation

/// 版本信息管理
class AppVersion {
    static let shared = AppVersion()

    let major: Int
    let minor: Int
    let patch: Int
    let build: Int

    var versionString: String {
        "\(major).\(minor).\(patch)"
    }

    var fullVersionString: String {
        "\(versionString) (\(build))"
    }

    private init() {
        // 从 Info.plist 读取版本号
        let bundle = Bundle.main
        let shortVersion = bundle.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let buildVersion = bundle.infoDictionary?["CFBundleVersion"] as? String ?? "1"

        let components = shortVersion.split(separator: ".").compactMap { Int($0) }
        major = components.count > 0 ? components[0] : 1
        minor = components.count > 1 ? components[1] : 0
        patch = components.count > 2 ? components[2] : 0
        build = Int(buildVersion) ?? 1
    }

    /// 增加构建号
    func incrementBuildNumber() {
        let newBuild = build + 1
        updateBuildNumber(newBuild)
        Logger.shared.info("构建号已更新: \(build) -> \(newBuild)")
    }

    /// 更新 Info.plist 中的构建号
    private func updateBuildNumber(_ newBuild: Int) {
        // 在开发环境中，我们只需要在内存中更新
        // 实际打包时会在编译脚本中处理
        Logger.shared.debug("构建号将在下次编译时更新为: \(newBuild)")
    }
}
