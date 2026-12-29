import ProjectDescription

let project = Project(
    name: "ConversationCoach",
    organizationName: "GoMall",
    options: .options(
        automaticSchemesOptions: .enabled(),
        disableBundleAccessors: false,
        disableSynthesizedResourceAccessors: false
    ),
    settings: .settings(
        base: [
            "SWIFT_VERSION": "6.0",
            "SWIFT_STRICT_CONCURRENCY": "complete",
            "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
        ]
    ),
    targets: [
        .target(
            name: "ConversationCoachCore",
            destinations: [.iPhone, .iPad, .appleWatch],
            product: .framework,
            bundleId: "com.gomall.ConversationCoachCore",
            deploymentTargets: .multiplatform(iOS: "26.0", watchOS: "26.0"),
            infoPlist: .default,
            sources: [
                "Models/**/*.swift",
                "Core/Metrics/**/*.swift",
                "Core/Coaching/**/*.swift",
                "Core/Export/**/*.swift",
                "Core/Speaker/**/*.swift",
            ],
            settings: .settings(
                base: [
                    "SWIFT_VERSION": "6.0",
                    "APPLICATION_EXTENSION_API_ONLY": "NO",
                ]
            )
        ),
        .target(
            name: "ConversationCoach",
            destinations: [.iPhone, .iPad],
            product: .app,
            bundleId: "com.gomall.ConversationCoach",
            deploymentTargets: .iOS("26.0"),
            infoPlist: .extendingDefault(
                with: [
                    "CFBundleDisplayName": "GoMall",
                    "CFBundleName": "ConversationCoach",
                    "UILaunchScreen": [:],
                    "UISupportedInterfaceOrientations": [
                        "UIInterfaceOrientationPortrait",
                    ],
                    "NSMicrophoneUsageDescription":
                        "GoMall listens on this iPhone so it can measure conversation pace and speaking-turn length. Audio is processed on device and is not stored by default.",
                    "NSSpeechRecognitionUsageDescription":
                        "GoMall transcribes conversations on this iPhone so you can review pace, turns, and a local transcript. Recognition stays on device.",
                    "UIBackgroundModes": ["audio"],
                ]
            ),
            sources: [
                "ConversationCoach/**/*.swift",
                "Features/**/*.swift",
                "Design/**/*.swift",
                "Core/Audio/**/*.swift",
                "Core/Speech/**/*.swift",
                "Core/Persistence/**/*.swift",
                "Core/WatchConnectivity/**/*.swift",
                "Core/Session/**/*.swift",
            ],
            resources: [
                "ConversationCoach/Resources/**",
            ],
            dependencies: [
                .target(name: "ConversationCoachCore"),
                .target(name: "ConversationCoachWatchApp"),
            ],
            settings: .settings(
                base: [
                    "SWIFT_VERSION": "6.0",
                    "TARGETED_DEVICE_FAMILY": "1,2",
                    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
                    "INFOPLIST_KEY_LSApplicationCategoryType": "public.app-category.healthcare-fitness",
                ]
            )
        ),
        .target(
            name: "ConversationCoachWatchApp",
            destinations: [.appleWatch],
            product: .app,
            bundleId: "com.gomall.ConversationCoach.watchkitapp",
            deploymentTargets: .watchOS("26.0"),
            infoPlist: .extendingDefault(
                with: [
                    "CFBundleDisplayName": "GoMall",
                    "WKApplication": true,
                    "WKCompanionAppBundleIdentifier": "com.gomall.ConversationCoach",
                    "WKRunsIndependentlyOfCompanionApp": false,
                ]
            ),
            sources: [
                "WatchApp/**/*.swift",
                "Design/**/*.swift",
            ],
            resources: [
                "WatchApp/Resources/**",
            ],
            dependencies: [
                .target(name: "ConversationCoachCore"),
            ],
            settings: .settings(
                base: [
                    "SWIFT_VERSION": "6.0",
                    "TARGETED_DEVICE_FAMILY": "4",
                    "SDKROOT": "watchos",
                    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
                    "SKIP_INSTALL": "YES",
                ]
            )
        ),
        .target(
            name: "ConversationCoachTests",
            destinations: [.iPhone, .iPad],
            product: .unitTests,
            bundleId: "com.gomall.ConversationCoachTests",
            deploymentTargets: .iOS("26.0"),
            infoPlist: .default,
            sources: [
                "Tests/**/*.swift",
            ],
            dependencies: [
                .target(name: "ConversationCoachCore"),
                .target(name: "ConversationCoach"),
            ],
            settings: .settings(
                base: [
                    "SWIFT_VERSION": "6.0",
                ]
            )
        ),
    ]
)
