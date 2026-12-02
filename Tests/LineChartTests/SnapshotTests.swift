import SnapshotTesting
import Testing
import UIKit
@testable import LineChart

/// What the chart looks like, to catch a change of appearance that the other tests can't see: area fill, grid, axes,
/// background, line width, dot colours, and the layout of the labels at each text size. The baselines in
/// `__Snapshots__` are what the chart draws: a change of drawing fails them, and the review of the new images is
/// the point.
///
/// Run `xcodebuild` with `TEST_RUNNER_RECORD_SNAPSHOTS=1` to record every image again (it strips the prefix and gives
/// the tests `RECORD_SNAPSHOTS=1`; without the prefix the variable never arrives); a missing image is recorded by a
/// plain run, which fails.
@MainActor
@Suite("Snapshots", .snapshots(record: ProcessInfo.processInfo.environment["RECORD_SNAPSHOTS"] == "1" ? .all : .missing))
struct SnapshotTests {
    enum TextSize: String, CaseIterable, CustomTestStringConvertible {
        case large, accessibilityLarge, accessibilityExtraExtraLarge

        var category: UIContentSizeCategory {
            switch self {
            case .large: return .large
            case .accessibilityLarge: return .accessibilityLarge
            case .accessibilityExtraExtraLarge: return .accessibilityExtraExtraLarge
            }
        }

        var testDescription: String { rawValue }
    }

    enum Appearance: String, CaseIterable, CustomTestStringConvertible {
        case light, dark

        var style: UIUserInterfaceStyle { self == .dark ? .dark : .light }

        /// Light images keep the plain name; dark ones add a suffix.
        func name(_ base: String) -> String { self == .dark ? "\(base)-dark" : base }

        var testDescription: String { rawValue }
    }

    /// The widths of the reports: a phone, a narrow and a wide iPad.
    static let widths: [CGFloat] = [343, 565, 735]

    /// A report chart's text size, width and appearance (a test takes two argument lists at most).
    struct ReportCase: CustomTestStringConvertible {
        let size: TextSize
        let width: CGFloat
        let appearance: Appearance

        var testDescription: String { "\(size)-\(Int(width))-\(appearance)" }

        /// What the reports give the chart: 240 points on a phone, 0.4 of the width otherwise.
        var height: CGFloat { width < 400 ? 240 : width * 0.4 }

        var imageName: String { appearance.name("\(size.rawValue)-\(Int(width))") }

        static let all: [ReportCase] = Appearance.allCases.flatMap { appearance in
            TextSize.allCases.flatMap { size in
                widths.map { ReportCase(size: size, width: $0, appearance: appearance) }
            }
        }
    }

    /// Sets the chart up as an app that supports dark mode would: the system background behind it and the system
    /// label colour for its text. The chart's own colours (lines, grid, axes, dots) are fixed and stay as they are.
    private func prepare(_ harness: ChartHarness, _ appearance: Appearance) {
        harness.chart.overrideUserInterfaceStyle = appearance.style
        harness.chart.backgroundColor = .systemBackground
        harness.chart.x.labels.textColor = .label
        harness.chart.y.labels.textColor = .label
    }

    /// Every pixel must match (after the library converts both images to 8-bit sRGB): a grid line or an axis is
    /// under one per cent of the pixels, which a looser comparison would let go.
    private func assertImage(
        of harness: ChartHarness,
        named name: String,
        textSize: TextSize = .large,
        redraw: Bool = true,
        fileID: StaticString = #fileID,
        file: StaticString = #filePath,
        testName: String = #function,
        line: UInt = #line,
        column: UInt = #column
    ) {
        // A selection is lost to a redraw.
        if redraw {
            harness.draw()
        }
        assertSnapshot(
            of: harness.chart,
            // The text size and the legibility weight are part of the traits the image is rendered with: the chart reads
            // them when it draws, and without them an image takes the simulator's own.
            as: .image(
                precision: 1,
                perceptualPrecision: 1,
                traits: UITraitCollection(traitsFrom: [
                    UITraitCollection(preferredContentSizeCategory: textSize.category),
                    // Not the simulator's Bold Text setting, which changes the glyphs.
                    UITraitCollection(legibilityWeight: .regular)
                ])
            ),
            named: name,
            fileID: fileID,
            file: file,
            // The function's name without its parameters, so an image keeps its name when a test gains an argument.
            testName: String(testName.prefix { $0 != "(" }),
            line: line,
            column: column
        )
    }

    // MARK: The report charts, as the app sets them up

    private let dates = ["12/28", "12/29", "12/30", "12/31", "01/01", "01/02", "01/03"]

    /// Items report: one line per item, dots, dates under the columns, shortening of big numbers on (the values stay
    /// under 1,000), a white plot, as `ItemsReportChartView` sets the chart up.
    @Test("The Items report chart, at the report widths and three text sizes, light and dark", arguments: ReportCase.all)
    func itemsReport(_ report: ReportCase) {
        let harness = ChartHarness(
            lines: [[0, 120, 480, 260, 600, 340, 520], [30, 90, 150, 60, 210, 180, 90]],
            xLabels: dates,
            width: report.width,
            height: report.height,
            contentSize: report.size.category
        )
        prepare(harness, report.appearance)
        harness.chart.chartBackgroundColor = .white
        harness.chart.shortenBigNumsOnYAxis = true
        harness.chart.dots.innerRadius = 6
        harness.chart.dots.innerRadiusHighlighted = 9
        harness.chart.dots.outerRadius = 8
        harness.chart.dots.outerRadiusHighlighted = 12

        assertImage(of: harness, named: report.imageName, textSize: report.size)
    }

    /// Orders report: two lines, no dots, a white plot, as `OrdersReportChartView` sets the chart up.
    @Test("The Orders report chart, at the report widths and three text sizes, light and dark", arguments: ReportCase.all)
    func ordersReport(_ report: ReportCase) {
        let harness = ChartHarness(
            lines: [[220, 340, 180, 520, 460, 610, 580], [60, 110, 40, 190, 150, 240, 200]],
            xLabels: dates,
            width: report.width,
            height: report.height,
            contentSize: report.size.category
        )
        prepare(harness, report.appearance)
        harness.chart.chartBackgroundColor = .white
        harness.chart.shortenBigNumsOnYAxis = true
        harness.chart.dots.visible = false

        assertImage(of: harness, named: report.imageName, textSize: report.size)
    }

    // MARK: Y values, and charts too small for their labels (light only: neither depends on the appearance)

    /// The Items report's setup: dots, dates under the columns, shortening on, a white plot.
    private func itemsChart(_ lines: [[CGFloat]], dates: [String]? = nil, height: CGFloat = 240, size: TextSize) -> ChartHarness {
        let harness = ChartHarness(lines: lines, xLabels: dates ?? self.dates, width: 343, height: height, contentSize: size.category)
        prepare(harness, .light)
        harness.chart.chartBackgroundColor = .white
        harness.chart.shortenBigNumsOnYAxis = true
        harness.chart.dots.innerRadius = 6
        harness.chart.dots.outerRadius = 8
        return harness
    }

    /// Order totals in the millions, as the reports shorten them: `200K` up to `1M`, then `1M2`, `1M4` and so on.
    @Test("Big values are shortened, with their first decimal after the suffix", arguments: [TextSize.large, .accessibilityExtraExtraLarge])
    func bigValues(size: TextSize) {
        let harness = itemsChart(
            [[180_000, 420_000, 950_000, 1_600_000, 1_250_000, 2_300_000, 1_900_000], [40_000, 90_000, 260_000, 380_000, 310_000, 640_000, 520_000]],
            size: size
        )
        assertImage(of: harness, named: size.rawValue, textSize: size)
    }

    /// Values under one: ticks a tenth apart, each with one decimal, where they used to read `0 0 0 0 0 1 1 1 1 1 1`.
    @Test("A range under one has decimals", arguments: [TextSize.large, .accessibilityExtraExtraLarge])
    func smallRange(size: TextSize) {
        let harness = itemsChart([[0.2, 0.45, 0.3, 0.8, 0.65, 0.9, 0.7]], size: size)
        assertImage(of: harness, named: size.rawValue, textSize: size)
    }

    @Test("A range under one in Russian, with a decimal comma")
    func smallRangeRussian() {
        let harness = itemsChart([[0.2, 0.45, 0.3, 0.8, 0.65, 0.9, 0.7]], size: .large)
        harness.chart.locale = Locale(identifier: "ru_RU")
        assertImage(of: harness, named: "ru")
    }

    /// 80 points tall at the largest text size: the room the labels need would leave the data less than half of what the
    /// axis insets give, so the chart keeps the insets and the data its height; the labels can overlap.
    @Test("A chart too short for its labels keeps the data's height")
    func tooShort() {
        let harness = itemsChart([[0, 120, 480, 260, 600, 340, 520]], height: 80, size: .accessibilityExtraExtraLarge)
        assertImage(of: harness, named: "accessibilityExtraExtraLarge", textSize: .accessibilityExtraExtraLarge)
    }

    /// Dates far wider than the chart at the largest text size: the side margins fall back to the axis inset, so the
    /// columns keep their order from left to right; the one date drawn can leave the chart.
    @Test("A chart too narrow for its dates keeps the data's width")
    func tooNarrow() {
        let longDate = String(repeating: "Wednesday ", count: 6)
        let harness = itemsChart([[0, 100, 50]], dates: [longDate, longDate, longDate], size: .accessibilityExtraExtraLarge)
        assertImage(of: harness, named: "accessibilityExtraExtraLarge", textSize: .accessibilityExtraExtraLarge)
    }

    // MARK: Everything the library can draw

    @Test("Default look: area under the lines, grid, axes, dots, a background", arguments: Appearance.allCases)
    func everythingOn(appearance: Appearance) {
        let harness = ChartHarness(lines: [[10, 40, 25, 60, 45, 80, 70], [5, 15, 35, 20, 30, 25, 50]])
        harness.chart.area = true
        harness.chart.chartBackgroundColor = UIColor(red: 0.93, green: 0.96, blue: 1, alpha: 1)
        prepare(harness, appearance)

        assertImage(of: harness, named: appearance.name("area"))
    }

    @Test("A selected column has larger, lighter dots", arguments: Appearance.allCases)
    func selected(appearance: Appearance) {
        let harness = ChartHarness(lines: [[10, 40, 25, 60, 45, 80, 70], [5, 15, 35, 20, 30, 25, 50]])
        prepare(harness, appearance)
        // The defaults give a selected dot the size of any other.
        harness.chart.dots.innerRadiusHighlighted = 10
        harness.chart.dots.outerRadiusHighlighted = 16
        harness.draw()

        harness.chart.selectDataPoint(atIndex: 3)

        assertImage(of: harness, named: appearance.name("selected"), redraw: false)
    }

    @Test("Lines without grid, axes, dots or labels", arguments: Appearance.allCases)
    func bare(appearance: Appearance) {
        let harness = ChartHarness(lines: [[10, 40, 25, 60, 45, 80, 70]])
        prepare(harness, appearance)
        harness.chart.x.grid.visible = false
        harness.chart.x.axis.visible = false
        harness.chart.dots.visible = false
        harness.chart.x.labels.visible = false
        harness.chart.y.labels.visible = false

        assertImage(of: harness, named: appearance.name("bare"))
    }

    @Test("Lines in a custom width, with an axis and a grid of their own colours", arguments: Appearance.allCases)
    func customColours(appearance: Appearance) {
        let harness = ChartHarness(lines: [[10, 40, 25, 60, 45, 80, 70]])
        prepare(harness, appearance)
        // The chart turns a colour into a layer colour with the system's appearance, not its own, so a system colour
        // is resolved here for the appearance being tested.
        let traits = UITraitCollection(userInterfaceStyle: appearance.style)
        func resolved(_ color: UIColor) -> UIColor { color.resolvedColor(with: traits) }
        harness.chart.lineWidth = 5
        harness.chart.colors = [resolved(.systemGreen)]
        harness.chart.x.grid.color = resolved(.systemPink)
        harness.chart.y.grid.color = resolved(.systemPink)
        harness.chart.x.axis.color = resolved(.label)
        harness.chart.y.axis.color = resolved(.label)
        harness.chart.x.labels.textColor = resolved(.systemBlue)
        harness.chart.y.labels.textColor = resolved(.systemOrange)

        assertImage(of: harness, named: appearance.name("custom"))
    }
}
