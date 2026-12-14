// swift-tools-version: 6.0
//
//  AIUsageKit — the AI usage engine behind Tisa Dynamic Island's AI tab.
//
//  Providers, pricing, stores and the dashboard views. No menu-bar app shell,
//  updater, shortcuts, launch-at-login or analytics.
//

import PackageDescription

let package = Package(
    name: "AIUsageKit",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(name: "AIUsageKit", type: .static, targets: ["AIUsageKit"])
    ],
    targets: [
        .target(
            name: "AIUsageKit",
            path: "Sources/AIUsageKit",
            resources: [
                .copy("Resources/ProviderIcons"),
                .copy("Resources/pricing_supplement.json"),
                .copy("Resources/pricing_litellm_snapshot.json"),
                .copy("Resources/pricing_models_dev_snapshot.json")
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(name: "AIUsageKitTests", dependencies: ["AIUsageKit"])
    ]
)
