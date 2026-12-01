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
        .testTarget(name: "LineChartTests", dependencies: ["LineChart"])
    ]
)
