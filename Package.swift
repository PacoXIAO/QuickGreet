// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "QuickGreet",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "QuickGreetCore", targets: ["QuickGreetCore"]),
        .executable(name: "QuickGreetApp", targets: ["QuickGreetApp"])
    ],
    targets: [
        .target(
            name: "QuickGreetCore",
            path: "Sources/QuickGreetCore"
        ),
        .executableTarget(
            name: "QuickGreetApp",
            dependencies: ["QuickGreetCore"],
            path: "Sources/QuickGreetApp",
            exclude: ["Resources/QuickGreet.iconset"],
            resources: [
                .copy("Resources/QuickGreetIcon.png"),
                .copy("Resources/QuickGreetIcon.icns")
            ]
        ),
        .testTarget(
            name: "QuickGreetCoreTests",
            dependencies: ["QuickGreetCore"],
            path: "Tests/QuickGreetCoreTests"
        )
    ]
)
