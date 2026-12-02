// swift-tools-version:5.9
import PackageDescription

// The package exists to test the library: `linechart/LineChart.swift` is the whole of it, and the rest
// of that folder is the demo app. See the README for the command.
let package = Package(
    name: "LineChart",
    platforms: [.iOS(.v14)],
    products: [
        .library(name: "LineChart", targets: ["LineChart"])
    ],
    dependencies: [
        // The version the app's own snapshot tests use, so images come out the same.
        .package(url: "https://github.com/pointfreeco/swift-snapshot-testing.git", exact: "1.19.7")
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
