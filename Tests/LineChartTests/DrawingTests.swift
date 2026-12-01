import Testing
import UIKit
@testable import LineChart

/// Drawing at the default text size.
@MainActor
@Suite("Drawing")
struct DrawingTests {
    private let week: [[CGFloat]] = [[0, 10, 40, 20, 60, 30, 50], [5, 5, 15, 10, 30, 20, 10]]

    /// Checks each line against the plot: its height against the scale the Y labels show, which are drawn
    /// apart from the lines, and its columns against the space between those labels and the right inset.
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
        let labelsEnd = try #require(harness.yLabels.map(\.frame.maxX).max())
        let plotEnd = harness.chart.bounds.width - harness.chart.x.axis.inset - harness.chart.chartInnerMargin

        for (layer, values) in zip(layers, data) {
            let points = harness.polyline(of: layer)
            try #require(points.count == values.count && values.count > 1)
            let step = (points[values.count - 1].x - points[0].x) / CGFloat(values.count - 1)
            #expect(points[0].x > labelsEnd && points[0].x < labelsEnd + 20)
            #expect(abs(points[values.count - 1].x - plotEnd) < 0.5)
            for (column, point) in points.enumerated() {
                #expect(abs(point.x - (points[0].x + CGFloat(column) * step)) < 0.5)
                #expect(abs(point.y - (bottom.y - (values[column] - bottom.value) * pointsPerUnit)) < 0.5)
            }
        }
    }

    @Test("Each line runs through its values across the plot, in its own colour")
    func linesPlotTheData() throws {
        let harness = ChartHarness(lines: week)

        harness.draw()

        try expectLines(of: harness, toPlot: week)
    }

    @Test("A dot marks every point of every line")
    func dotsMarkThePoints() throws {
        let harness = ChartHarness(lines: week)

        harness.draw()
        let points = week.indices
            .flatMap { harness.polyline(of: harness.lineLayer($0)) }
            .sorted { ($0.x, $0.y) < ($1.x, $1.y) }
        let centres = harness.dots.map { CGPoint(x: $0.frame.midX, y: $0.frame.midY) }

        try #require(points.count == 14 && centres.count == 14)
        for (centre, point) in zip(centres, points) {
            #expect(abs(centre.x - point.x) < 0.5 && abs(centre.y - point.y) < 0.5)
        }
    }

    enum Part: CaseIterable {
        case dots, xLabels, yLabels
    }

    @Test("Dots, X labels and Y labels can each be turned off", arguments: Part.allCases)
    func hiddenParts(_ hidden: Part) {
        let harness = ChartHarness(lines: week)
        harness.chart.dots.visible = hidden != .dots
        harness.chart.x.labels.visible = hidden != .xLabels
        harness.chart.y.labels.visible = hidden != .yLabels

        harness.draw()

        #expect(harness.dots.isEmpty == (hidden == .dots))
        #expect(harness.xLabels.isEmpty == (hidden == .xLabels))
        #expect(harness.yLabels.isEmpty == (hidden == .yLabels))
        #expect(harness.lineLayers.count == 2)
    }

    @Test("Lines and dots animate in unless animation is turned off", arguments: [true, false])
    func animation(isOn: Bool) throws {
        let harness = ChartHarness(lines: week)
        harness.chart.animation.enabled = isOn

        harness.draw()
        let layers: [CALayer] = harness.lineLayers + harness.dots

        try #require(layers.count == 16)
        #expect(layers.allSatisfy { ($0.animationKeys()?.isEmpty == false) == isOn })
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

    @Test("A smaller grid count gives fewer Y labels")
    func gridCount() throws {
        let usual = ChartHarness(lines: week)
        usual.draw()
        let sparse = ChartHarness(lines: week)
        sparse.chart.y.grid.count = 3

        sparse.draw()

        try requireVisible(sparse.yLabels, atLeast: 2)
        #expect(sparse.yLabels.count < usual.yLabels.count)
        #expect(sparse.yTexts.first == "0")
    }

    @Test("Drawing new data replaces what was drawn before")
    func redrawReplaces() throws {
        let harness = ChartHarness(lines: week)
        harness.draw()
        let subviews = harness.chart.subviews.count
        let layers = try #require(harness.chart.layer.sublayers?.count)
        // Same size as before, another shape and ten times the values.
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

        #expect(harness.layout == fresh.layout)
        // Nothing of the old drawing stays behind, seen or not.
        #expect(harness.chart.subviews.count == subviews)
        #expect(harness.chart.layer.sublayers?.count == layers)
    }

    @Test("clear() redraws without the data and keeps a Y axis")
    func clearing() throws {
        let harness = ChartHarness(lines: week)
        harness.draw()
        try #require(!harness.lineLayers.isEmpty && !harness.dots.isEmpty && !harness.xLabels.isEmpty)
        let before = harness.yTexts

        harness.chart.clear()
        harness.flush()

        #expect(harness.lineLayers.isEmpty)
        #expect(harness.dots.isEmpty)
        #expect(harness.xLabels.isEmpty)
        try requireVisible(harness.yLabels, atLeast: 2)
        #expect(harness.yTexts != before)
    }

    @Test("clearAll() redraws an empty view")
    func clearingAll() throws {
        let harness = ChartHarness(lines: week)
        harness.draw()
        try #require(!harness.lineLayers.isEmpty && !harness.dots.isEmpty && !harness.xLabels.isEmpty)
        let before = harness.yTexts

        harness.chart.clearAll()
        harness.flush()

        #expect(harness.lineLayers.isEmpty)
        #expect(harness.dots.isEmpty)
        #expect(harness.xLabels.isEmpty)
        // The known defect leaves the axis of an empty chart, never the old one.
        try #require(harness.yTexts != before)
        withKnownIssue("clearAll() behaves like clear(): the Y labels stay") {
            #expect(harness.chart.subviews.isEmpty)
        }
    }

    @Test("Laying a dot out again leaves it with one inner circle")
    func dotLayout() throws {
        let harness = ChartHarness(lines: week)
        harness.draw()
        let dot = try #require(harness.dots.first)
        dot.layoutIfNeeded()
        try #require(dot.sublayers?.count == 1)

        for _ in 0 ..< 2 {
            dot.setNeedsLayout()
            dot.layoutIfNeeded()
        }

        let circles = dot.sublayers?.count ?? 0
        try #require(circles == 1 || circles == 3)
        withKnownIssue("Every layout pass adds a circle and removes none") {
            #expect(circles == 1)
        }
    }

    /// The app adds one to anchor its popover.
    @Test("A redraw keeps a view the chart's owner added")
    func ownersViews() {
        let harness = ChartHarness(lines: week)
        harness.draw()
        let marker = UIView()
        harness.chart.addSubview(marker)

        harness.draw()

        withKnownIssue("Drawing removes every subview, not only its labels") {
            #expect(marker.superview === harness.chart)
        }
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
