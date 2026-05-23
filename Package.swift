// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "MacCleaner",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(
            name: "MacCleaner",
            targets: ["MacCleaner"]
        )
    ],
    targets: [
        .executableTarget(
            name: "MacCleaner",
            path: "MacCleaner",
            exclude: [
                "Info.plist",
                "MacCleaner.entitlements"
            ],
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "MacCleanerTests",
            dependencies: ["MacCleaner"],
            path: "MacCleanerTests"
        )
    ]
)
