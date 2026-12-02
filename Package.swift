// swift-tools-version: 6.2
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "Cap",
    platforms: [.macOS(.v13)],
    dependencies: [
        // Software updates (one-click install). The only outside code Cap uses. MIT licence, see THIRD-PARTY-NOTICES.md.
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.10.1"),
    ],
    targets: [
        .executableTarget(
            name: "Cap",
            dependencies: [.product(name: "Sparkle", package: "Sparkle")]
        ),
    ]
)
