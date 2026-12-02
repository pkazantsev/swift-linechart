// swift-tools-version:5.9
import PackageDescription

// The library is `linechart/LineChart.swift`; the rest of that folder is the demo app. Apps add the package and
// link the `LineChart` product; the tests run from it too (see the README for the command).
let package = Package(
    name: "LineChart",
    platforms: [.iOS(.v14)],
    products: [
        .library(name: "LineChart", targets: ["LineChart"])
    ],
    dependencies: [
        // Only the tests use it. `Package.resolved` keeps them on 1.19.7, the version the images were made with; the
        // range leaves an app that adds this package free to move.
        .package(url: "https://github.com/pointfreeco/swift-snapshot-testing.git", from: "1.19.7")
    ],
    targets: [
        .target(
            name: "LineChart",
            path: "linechart",
            exclude: [
                "AppDelegate.swift",
                "Images.xcassets",
                "Info.plist",
                "Launch Screen.storyboard",
                "MainViewController.swift"
            ],
            sources: ["LineChart.swift"]
        ),
        .testTarget(
            name: "LineChartTests",
            dependencies: [
                "LineChart",
                .product(name: "SnapshotTesting", package: "swift-snapshot-testing")
            ],
            // The baselines, next to the tests that make them.
            exclude: ["__Snapshots__"]
        )
    ]
)
