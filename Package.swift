// swift-tools-version: 6.4
import PackageDescription

// App 端的程式幾乎都在主執行緒上跟 AppKit、Carbon 打交道，預設隔離在 MainActor 最省事。
// ClipCore 是純邏輯（資料庫、搜尋），不設預設隔離，由 ClipStore actor 自己保護狀態。
let mainActorByDefault: [SwiftSetting] = [.defaultIsolation(MainActor.self)]

let package = Package(
    name: "OhMyClipboard",
    defaultLocalization: "en",
    platforms: [.macOS(.v26)],
    products: [
        .executable(name: "OhMyClipboard", targets: ["OhMyClipboard"]),
    ],
    dependencies: [
        // 自動更新（下載、驗證簽章、替換 app、重新啟動）。
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.10.1"),
    ],
    targets: [
        .target(name: "ClipCore"),
        .target(name: "ClipMac", dependencies: ["ClipCore", .product(name: "Sparkle", package: "Sparkle")], resources: [.process("Resources")], swiftSettings: mainActorByDefault),
        .executableTarget(name: "OhMyClipboard", dependencies: ["ClipMac", "ClipCore"], swiftSettings: mainActorByDefault),
        .executableTarget(name: "ShelfSnapshot", dependencies: ["ClipMac", "ClipCore"], swiftSettings: mainActorByDefault),
        .testTarget(name: "ClipCoreTests", dependencies: ["ClipCore"]),
        .testTarget(name: "ClipMacTests", dependencies: ["ClipMac", "ClipCore"], swiftSettings: mainActorByDefault),
    ]
)
