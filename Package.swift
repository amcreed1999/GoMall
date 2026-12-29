// swift-tools-version: 6.0
// Linux/macOS verification package for the pure-Swift ConversationCoachCore module.
// The iOS and watchOS apps are generated with Tuist (`tuist generate`) on macOS.

import PackageDescription

let package = Package(
    name: "ConversationCoachCore",
    platforms: [
        .macOS(.v14),
        .iOS(.v18),
        .watchOS(.v11),
    ],
    products: [
        .library(name: "ConversationCoachCore", targets: ["ConversationCoachCore"]),
    ],
    targets: [
        .target(
            name: "ConversationCoachCore",
            path: ".",
            exclude: [
                "README.md",
                "SECURITY.md",
                "CONTRIBUTING.md",
                "LICENSE",
                "Project.swift",
                "Tuist.swift",
                "ConversationCoach",
                "Features",
                "WatchApp",
                "Design",
                ".impeccable.md",
                "Core/Audio",
                "Core/Speech",
                "Core/Persistence",
                "Core/WatchConnectivity",
                "Core/Session",
            ],
            sources: [
                "Models",
                "Core/Metrics",
                "Core/Coaching",
                "Core/Export",
                "Core/Speaker",
            ]
        ),
        .testTarget(
            name: "ConversationCoachTests",
            dependencies: ["ConversationCoachCore"],
            path: "Tests"
        ),
    ]
)
