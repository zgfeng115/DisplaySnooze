// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DisplaySnooze",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "DisplaySnooze", targets: ["DisplaySnooze"])
    ],
    dependencies: [],
    targets: [
        .executableTarget(
            name: "DisplaySnooze",
            dependencies: [],
            path: "DisplaySnooze",
            exclude: [
                "Assets.xcassets",
                "Resources/Info.plist"
            ],
            swiftSettings: [
                .unsafeFlags(["-parse-as-library"])
            ]
        )
    ]
)
