// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DesignKit",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "DesignKit", targets: ["DesignKit"]),
        .executable(name: "DesignKitPreview", targets: ["DesignKitPreview"]),
    ],
    targets: [
        .target(name: "DesignKit", path: "native/Sources/DesignKit"),
        // A catalogue of the kit's real components on sample data (docs/preview.md). Never synced.
        .executableTarget(name: "DesignKitPreview", dependencies: ["DesignKit"], path: "native/Sources/DesignKitPreview"),
        .testTarget(name: "DesignKitTests", dependencies: ["DesignKit"], path: "native/Tests/DesignKitTests", resources: [.copy("Fixtures")]),
    ]
)
