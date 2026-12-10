// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "OtsukareCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "OtsukareCore", targets: ["OtsukareCore"])
    ],
    dependencies: [
        .package(url: "https://github.com/weichsel/ZIPFoundation.git", .upToNextMinor(from: "0.9.19")),
    ],
    targets: [
        .target(name: "OtsukareCore", dependencies: ["ZIPFoundation"]),
        .testTarget(name: "OtsukareCoreTests", dependencies: ["OtsukareCore", "ZIPFoundation"], exclude: ["TemplateExport/Fixtures"])
    ]
)
