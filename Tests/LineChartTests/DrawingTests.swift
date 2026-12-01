import Testing
import UIKit
@testable import LineChart

@MainActor
@Suite("Drawing")
struct DrawingTests {
    private let week: [[CGFloat]] = [[0, 10, 40, 20, 60, 30, 50], [5, 5, 15, 10, 30, 20, 10]]

    @Test("Each line of data gets a line in its own colour")
    func oneLayerPerLine() {
        let harness = ChartHarness(lines: week)

        harness.draw()

        #expect(harness.lineLayers.map(\.strokeColor) == harness.chart.colors.prefix(2).map(\.cgColor))
    }

    @Test("With room for them, every column has its label, centred on the column")
    func xLabelsAreCentredOnColumns() {
        let harness = ChartHarness(lines: week)

        harness.draw()
        let centres = harness.xLabels.map(\.frame.midX)

        #expect(harness.xLabels.compactMap(\.text) == ["00", "01", "02", "03", "04", "05", "06"])
        for (column, centre) in centres.enumerated() {
            #expect(abs(centre - harness.x(ofColumn: column)) <= 1)
        }
    }

    @Test("X labels that would overlap the previous one are left out")
    func crowdedXLabelsAreSkipped() {
        let harness = ChartHarness(lines: [(0 ..< 60).map { CGFloat($0) }])

        harness.draw()

        #expect(harness.xLabels.count < 60)
        #expect(overlappingNeighbours(harness.xLabels) == 0)
    }

    @Test("The X labels sit in the bottom inset")
    func xLabelsUseTheBottomInset() {
        let harness = ChartHarness(lines: week)

        harness.draw()

        #expect(harness.xLabels.allSatisfy { $0.frame.minY == 216 && $0.frame.height == 24 })
    }

    @Test("Y labels run from zero to the largest value")
    func yLabelsCoverTheData() {
        let harness = ChartHarness(lines: week)

        harness.draw()

        #expect(harness.yTexts.first == "0")
        #expect(harness.yTexts.last == "60")
    }

    @Test("The Y axis reaches below zero for negative values")
    func negativeValues() {
        let harness = ChartHarness(lines: [[-40, 0, 40]])

        harness.draw()

        #expect(harness.yTexts.first == "-40")
        #expect(harness.yTexts.last == "40")
    }

    @Test("Drawing again replaces what was drawn before")
    func redrawDoesNotAccumulate() {
        let harness = ChartHarness(lines: week)
        harness.draw()
        let labels = harness.chart.subviews.count
        let layers = harness.chart.layer.sublayers?.count

        harness.draw()

        #expect(harness.chart.subviews.count == labels)
        #expect(harness.chart.layer.sublayers?.count == layers)
    }

    @Test("Clearing removes the lines, dots and X labels")
    func clearing() {
        let harness = ChartHarness(lines: week)
        harness.draw()

        harness.chart.clearAll()
        harness.draw()

        #expect(harness.lineLayers.isEmpty)
        #expect(harness.dots.isEmpty)
        #expect(harness.xLabels.isEmpty)
    }

    @Test("Without custom values the X labels number the columns")
    func defaultXLabels() {
        let harness = ChartHarness(lines: [[3, 4, 9]], xLabels: [])

        harness.draw()

        #expect(harness.xLabels.compactMap(\.text) == ["0", "1", "2"])
        withKnownIssue("The label width is measured from the custom values only, so it is zero") {
            #expect(harness.xLabels.allSatisfy { $0.frame.width > 0 })
        }
    }
}
