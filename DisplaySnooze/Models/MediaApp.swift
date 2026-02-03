import Foundation

/// 媒体应用信息
struct MediaApp: Codable, Identifiable, Hashable {
    let id: String
    let bundleIdentifier: String
    let appName: String
    let appType: AppType
    var isEnabled: Bool

    enum AppType: String, Codable {
        case videoPlayer = "videoPlayer"
        case browser = "browser"
        case musicPlayer = "musicPlayer"
        case meeting = "meeting"
    }

    init(id: String, bundleIdentifier: String, appName: String, appType: AppType, isEnabled: Bool = true) {
        self.id = id
        self.bundleIdentifier = bundleIdentifier
        self.appName = appName
        self.appType = appType
        self.isEnabled = isEnabled
    }
}

/// 预设的媒体应用白名单
extension MediaApp {
    static let defaultWhitelist: [MediaApp] = [
        // 系统应用
        MediaApp(id: "quicktime", bundleIdentifier: "com.apple.QuickTimePlayerX", appName: "QuickTime Player", appType: .videoPlayer),
        MediaApp(id: "dvd", bundleIdentifier: "com.apple.DVDPlayer", appName: "DVD Player", appType: .videoPlayer),
        MediaApp(id: "music", bundleIdentifier: "com.apple.Music", appName: "Music", appType: .musicPlayer),
        MediaApp(id: "tv", bundleIdentifier: "com.apple.TV", appName: "TV", appType: .videoPlayer),
        MediaApp(id: "facetime", bundleIdentifier: "com.apple.FaceTime", appName: "FaceTime", appType: .meeting),

        // 第三方视频应用
        MediaApp(id: "vlc", bundleIdentifier: "org.videolan.vlc", appName: "VLC", appType: .videoPlayer),
        MediaApp(id: "iina", bundleIdentifier: "com.colliderli.iina", appName: "IINA", appType: .videoPlayer),
        MediaApp(id: "spotify", bundleIdentifier: "com.spotify.client", appName: "Spotify", appType: .musicPlayer),

        // 中国视频应用
        MediaApp(id: "iqiyi", bundleIdentifier: "com.iqiyi.player", appName: "爱奇艺", appType: .videoPlayer),
        MediaApp(id: "tencentvideo", bundleIdentifier: "com.tencent.TencentVideo", appName: "腾讯视频", appType: .videoPlayer),
        MediaApp(id: "youku", bundleIdentifier: "com.youku.YoukuMac", appName: "优酷", appType: .videoPlayer),
        MediaApp(id: "bilibili", bundleIdentifier: "com.desktop.Bilibili", appName: "Bilibili", appType: .videoPlayer),

        // 浏览器
        MediaApp(id: "safari", bundleIdentifier: "com.apple.Safari", appName: "Safari", appType: .browser),
        MediaApp(id: "chrome", bundleIdentifier: "com.google.Chrome", appName: "Google Chrome", appType: .browser),
        MediaApp(id: "edge", bundleIdentifier: "com.microsoft.edgemac", appName: "Microsoft Edge", appType: .browser),
        MediaApp(id: "firefox", bundleIdentifier: "org.mozilla.firefox", appName: "Firefox", appType: .browser),

        // 会议软件
        MediaApp(id: "zoom", bundleIdentifier: "us.zoom.xos", appName: "Zoom", appType: .meeting),
        MediaApp(id: "teams", bundleIdentifier: "com.microsoft.teams", appName: "Microsoft Teams", appType: .meeting),
        MediaApp(id: "slack", bundleIdentifier: "com.tinyspeck.slackmacgap", appName: "Slack", appType: .meeting),
        MediaApp(id: "discord", bundleIdentifier: "com.hnc.Discord", appName: "Discord", appType: .meeting),
    ]
}
