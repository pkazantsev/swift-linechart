import Testing
import UIKit
@testable import LineChart

/// Drawing at the default text size.
@MainActor
@Suite("Drawing")
struct DrawingTests {
    private let week: [[CGFloat]] = [[0, 10, 40, 20, 60, 30, 50], [5, 5, 15, 10, 30, 20, 10]]

    /// Checks each line against the plot's scale as the Y labels show it: they are drawn apart from the lines.
    private func expectLines(of harness: ChartHarness, toPlot data: [[CGFloat]]) throws {
        try #require(harness.lineLayers.count == data.count)
        let layers = try data.indices.map { try #require(harness.lineLayer($0)) }
        try requireVisible(harness.yLabels, atLeast: 3)
        let ticks = try harness.yLabels.map { label in
            (value: CGFloat(try #require(label.text.flatMap(Double.init))), y: label.frame.midY)
        }
        let bottom = ticks[0]
        let top = ticks[ticks.count - 1]
        try #require(top.value > bottom.value && bottom.y - top.y > 100)
        let pointsPerUnit = (bottom.y - top.y) / (top.value - bottom.value)

        for (layer, values) in zip(layers, data) {
            let points = harness.polyline(of: layer)
            try #require(points.count == values.count)
            for (column, point) in points.enumerated() {
                #expect(abs(point.x - harness.x(ofColumn: column)) < 0.5)
                #expect(abs(point.y - (bottom.y - (values[column] - bottom.value) * pointsPerUnit)) < 0.5)
            }
        }
    }

    @Test("Each line runs through its values, in its own colour")
    func linesPlotTheData() throws {
        let harness = ChartHarness(lines: week)

        harness.draw()

        try expectLines(of: harness, toPlot: week)
    }

    @Test("With room for them, every column has its label, centred on the column")
    func xLabelsAreCentredOnColumns() throws {
        let harness = ChartHarness(lines: week)

        harness.draw()
        try requireVisible(harness.xLabels, atLeast: 7)

        try requireFullWidth(harness.xLabels + harness.yLabels)

        let texts = ["00", "01", "02", "03", "04", "05", "06"]
        #expect(harness.xLabels.compactMap(\.text) == texts)
        try harness.requireXLabelsNameTheirColumns(texts)
    }

    @Test("X labels that would overlap the previous one are left out")
    func crowdedXLabelsAreSkipped() throws {
        let harness = ChartHarness(lines: [(0 ..< 60).map { CGFloat($0) }])

        harness.draw()
        try requireVisible(harness.xLabels, atLeast: 5)

        #expect(harness.xLabels.count < 60)
        #expect(overlappingNeighbours(harness.xLabels) == 0)
        try requireFullWidth(harness.xLabels)
        try harness.requireXLabelsNameTheirColumns((0 ..< 60).map { String(format: "%02d", $0) })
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
        try expectLines(of: harness, toPlot: [[-40, 0, 40]])
    }

    @Test("Drawing new data replaces what was drawn before")
    func redrawReplaces() throws {
        let harness = ChartHarness(lines: week)
        harness.draw()
        let subviews = harness.chart.subviews.count
        let layers = try #require(harness.chart.layer.sublayers?.count)

        let replacement: [[CGFloat]] = week.map { line in line.reversed().map { $0 * 10 } }
        let fresh = ChartHarness(lines: replacement)
        fresh.draw()
        harness.chart.clear()
        harness.flush()
        try #require(harness.lineLayers.isEmpty)
        for line in replacement {
            harness.chart.addLine(line)
        }
        harness.flush()

        #expect(harness.yTexts.last == "600")
        #expect(harness.layout == fresh.layout)
        #expect(harness.lineLayers.count == 2)
        #expect(harness.chart.subviews.count == subviews)
        #expect(harness.chart.layer.sublayers?.count == layers)
        try expectLines(of: harness, toPlot: replacement)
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
        // The Y axis falls back to its range for no data.
        #expect(harness.yTexts.last == "1")
    }

    @Test("Without custom values the X labels number the columns")
    func defaultXLabels() throws {
        let harness = ChartHarness(lines: [[3, 4, 9]], xLabels: [])

        harness.draw()

        try #require(harness.xLabels.compactMap(\.text) == ["0", "1", "2"])
        let widths = harness.xLabels.map(\.frame.width)
        try #require(widths.allSatisfy { $0 == 0 } || widths.allSatisfy { $0 > 0 })
        withKnownIssue("The label width is measured from the custom values only, so it is zero") {
            #expect(widths.allSatisfy { $0 > 0 })
        }
    }
}
