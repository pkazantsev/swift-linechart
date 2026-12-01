import SnapshotTesting
import Testing
import UIKit
@testable import LineChart

/// What the chart looks like, to catch a change of appearance that the other tests can't see: area fill, grid, axes,
/// background, line width, dot colours. The baselines in `__Snapshots__` are what the chart draws today, defects
/// included (the labels of the accessibility sizes overlap, the finger line is never visible): a fix changes them,
/// and the review of its images is the point.
///
/// Set `RECORD_SNAPSHOTS=1` to record every image again; a missing image is recorded by a plain run, which fails.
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

    /// The widths of the reports: a phone, a narrow and a wide iPad.
    static let widths: [CGFloat] = [343, 565, 735]

    /// Compared exactly: a grid line or an axis is under one per cent of the pixels, which a looser comparison
    /// would let go.
    private func assertImage(
        of harness: ChartHarness,
        named name: String,
        redraw: Bool = true,
        fileID: StaticString = #fileID,
        file: StaticString = #filePath,
        testName: String = #function,
        line: UInt = #line,
        column: UInt = #column
    ) {
        harness.chart.backgroundColor = .white
        // A selection is lost to a redraw.
        if redraw {
            harness.draw()
        }
        assertSnapshot(
            of: harness.chart,
            as: .image(precision: 1, perceptualPrecision: 1),
            named: name,
            fileID: fileID,
            file: file,
            testName: testName,
            line: line,
            column: column
        )
    }

    // MARK: The report charts, as the app sets them up

    private let dates = ["12/28", "12/29", "12/30", "12/31", "01/01", "01/02", "01/03"]

    /// Items report: one line per item, dots, big numbers shortened, dates under the columns.
    @Test("The Items report chart, at the report widths and three text sizes", arguments: TextSize.allCases, widths)
    func itemsReport(size: TextSize, width: CGFloat) {
        let harness = ChartHarness(
            lines: [[0, 120, 480, 260, 600, 340, 520], [30, 90, 150, 60, 210, 180, 90]],
            xLabels: dates,
            width: width,
            contentSize: size.category
        )
        harness.chart.shortenBigNumsOnYAxis = true

        assertImage(of: harness, named: "\(size.rawValue)-\(Int(width))")
    }

    /// Orders report: two lines, no dots.
    @Test("The Orders report chart, at the report widths and three text sizes", arguments: TextSize.allCases, widths)
    func ordersReport(size: TextSize, width: CGFloat) {
        let harness = ChartHarness(
            lines: [[220, 340, 180, 520, 460, 610, 580], [60, 110, 40, 190, 150, 240, 200]],
            xLabels: dates,
            width: width,
            contentSize: size.category
        )
        harness.chart.shortenBigNumsOnYAxis = true
        harness.chart.dots.visible = false

        assertImage(of: harness, named: "\(size.rawValue)-\(Int(width))")
    }

    // MARK: Everything the library can draw

    @Test("Default look: area under the lines, grid, axes, dots, a background")
    func everythingOn() {
        let harness = ChartHarness(lines: [[10, 40, 25, 60, 45, 80, 70], [5, 15, 35, 20, 30, 25, 50]])
        harness.chart.area = true
        harness.chart.chartBackgroundColor = UIColor(red: 0.93, green: 0.96, blue: 1, alpha: 1)

        assertImage(of: harness, named: "area")
    }

    @Test("A selected column has larger, lighter dots")
    func selected() {
        let harness = ChartHarness(lines: [[10, 40, 25, 60, 45, 80, 70], [5, 15, 35, 20, 30, 25, 50]])
        harness.chart.backgroundColor = .white
        harness.draw()

        harness.chart.selectDataPoint(atIndex: 3)

        assertImage(of: harness, named: "selected", redraw: false)
    }

    @Test("Lines without grid, axes, dots or labels")
    func bare() {
        let harness = ChartHarness(lines: [[10, 40, 25, 60, 45, 80, 70]])
        harness.chart.x.grid.visible = false
        harness.chart.x.axis.visible = false
        harness.chart.dots.visible = false
        harness.chart.x.labels.visible = false
        harness.chart.y.labels.visible = false

        assertImage(of: harness, named: "bare")
    }

    @Test("Lines in a custom width, with an axis and a grid of their own colours")
    func customColours() {
        let harness = ChartHarness(lines: [[10, 40, 25, 60, 45, 80, 70]])
        harness.chart.lineWidth = 5
        harness.chart.colors = [.systemGreen]
        harness.chart.x.grid.color = .systemPink
        harness.chart.y.grid.color = .systemPink
        harness.chart.x.axis.color = .black
        harness.chart.y.axis.color = .black
        harness.chart.x.labels.textColor = .systemBlue
        harness.chart.y.labels.textColor = .systemOrange

        assertImage(of: harness, named: "custom")
    }
}
