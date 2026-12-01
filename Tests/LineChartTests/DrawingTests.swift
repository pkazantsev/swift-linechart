import Testing
import UIKit
@testable import LineChart

/// Drawing at the default text size.
@MainActor
@Suite("Drawing")
struct DrawingTests {
    private let week: [[CGFloat]] = [[0, 10, 40, 20, 60, 30, 50], [5, 5, 15, 10, 30, 20, 10]]

    @Test("Each line runs through its values, in its own colour")
    func linesPlotTheData() throws {
        let harness = ChartHarness(lines: week)

        harness.draw()
        let layers = harness.lineLayers
        try #require(layers.map(\.strokeColor) == harness.chart.colors.prefix(2).map(\.cgColor))
        let columns = (0 ..< 7).map { harness.x(ofColumn: $0) }
        let first = vertices(of: layers[0].path)
        try #require(first.count == 7)
        // The first line starts at 0 and peaks at 60, which gives the vertical scale.
        let zero = first[0].y
        let pointsPerUnit = (zero - first[4].y) / 60
        try #require(pointsPerUnit > 1)

        for (layer, values) in zip(layers, week) {
            let points = vertices(of: layer.path)
            try #require(points.count == values.count)
            for (column, point) in points.enumerated() {
                #expect(abs(point.x - columns[column]) < 0.5)
                #expect(abs(point.y - (zero - values[column] * pointsPerUnit)) < 0.5)
            }
        }
    }

    @Test("With room for them, every column has its label, centred on the column")
    func xLabelsAreCentredOnColumns() throws {
        let harness = ChartHarness(lines: week)

        harness.draw()
        try requireVisible(harness.xLabels, atLeast: 7)

        #expect(harness.xLabels.compactMap(\.text) == ["00", "01", "02", "03", "04", "05", "06"])
        for (column, label) in harness.xLabels.enumerated() {
            // A label at either end may move inwards to stay inside the chart.
            let half = label.frame.width / 2
            let expected = min(max(harness.x(ofColumn: column), half), harness.chart.bounds.width - half)
            #expect(abs(label.frame.midX - expected) <= 1)
        }
    }

    @Test("X labels that would overlap the previous one are left out")
    func crowdedXLabelsAreSkipped() throws {
        let harness = ChartHarness(lines: [(0 ..< 60).map { CGFloat($0) }])

        harness.draw()
        try requireVisible(harness.xLabels, atLeast: 5)

        #expect(harness.xLabels.count < 60)
        #expect(overlappingNeighbours(harness.xLabels) == 0)
    }

    @Test("The X labels sit in the bottom inset")
    func xLabelsUseTheBottomInset() throws {
        let harness = ChartHarness(lines: week)

        harness.draw()
        try requireVisible(harness.xLabels, atLeast: 7)

        #expect(harness.xLabels.allSatisfy { $0.frame.minY == 216 && $0.frame.height == 24 })
    }

    @Test("Y labels run from zero to the largest value")
    func yLabelsCoverTheData() throws {
        let harness = ChartHarness(lines: week)

        harness.draw()
        try requireVisible(harness.yLabels, atLeast: 3)

        #expect(harness.yTexts.first == "0")
        #expect(harness.yTexts.last == "60")
    }

    @Test("The Y axis reaches below zero for negative values")
    func negativeValues() throws {
        let harness = ChartHarness(lines: [[-40, 0, 40]])

        harness.draw()
        try requireVisible(harness.yLabels, atLeast: 3)

        #expect(harness.yTexts.first == "-40")
        #expect(harness.yTexts.last == "40")
    }

    @Test("Drawing new data replaces what was drawn before")
    func redrawReplaces() throws {
        let harness = ChartHarness(lines: week)
        harness.draw()
        let subviews = harness.chart.subviews.count
        let layers = try #require(harness.chart.layer.sublayers?.count)

        harness.chart.clear()
        week.forEach { line in harness.chart.addLine(line.map { $0 * 10 }) }
        harness.flush()

        #expect(harness.yTexts.last == "600")
        #expect(harness.lineLayers.count == 2)
        #expect(harness.chart.subviews.count == subviews)
        #expect(harness.chart.layer.sublayers?.count == layers)
    }

    @Test("Clearing redraws without the lines, dots and X labels")
    func clearing() throws {
        let harness = ChartHarness(lines: week)
        harness.draw()
        try #require(!harness.lineLayers.isEmpty && !harness.dots.isEmpty && !harness.xLabels.isEmpty)

        harness.chart.clearAll()
        harness.flush()

        #expect(harness.lineLayers.isEmpty)
        #expect(harness.dots.isEmpty)
        #expect(harness.xLabels.isEmpty)
    }

    @Test("Without custom values the X labels number the columns")
    func defaultXLabels() throws {
        let harness = ChartHarness(lines: [[3, 4, 9]], xLabels: [])

        harness.draw()

        try #require(harness.xLabels.compactMap(\.text) == ["0", "1", "2"])
        withKnownIssue("The label width is measured from the custom values only, so it is zero") {
            #expect(harness.xLabels.allSatisfy { $0.frame.width > 0 })
        }
    }
}
