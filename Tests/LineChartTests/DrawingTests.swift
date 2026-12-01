import Testing
import UIKit
@testable import LineChart

/// Drawing at the default text size.
@MainActor
@Suite("Drawing")
struct DrawingTests {
    private let week: [[CGFloat]] = [[0, 10, 40, 20, 60, 30, 50], [5, 5, 15, 10, 30, 20, 10]]

    @Test("Each line runs through its values across the plot, in its own colour")
    func linesPlotTheData() throws {
        let harness = ChartHarness(lines: week)

        harness.draw()

        try harness.requireLines(toPlot: week)
    }

    /// The layout change must leave the chart as it is at the default text size. So must a fix of `LinearScale`:
    /// the chart adds the inner margin itself, and a scale that honours its range start would add it twice.
    @Test("At the default text size the plot keeps its margins and ticks")
    func defaultMargins() throws {
        let harness = ChartHarness(lines: week)

        harness.draw()
        let first = harness.polyline(of: harness.lineLayer(0))
        try #require(first.count == 7)

        // 0 and 60, the first line's first and fifth values, are the bottom and top of the scale.
        #expect(first[0] == CGPoint(x: 31, y: 208))
        #expect(abs(first[4].y - 32) < 0.5)
        #expect(abs(first[6].x - 317) < 0.5)
        #expect(harness.yTexts == (0 ... 12).map { String($0 * 5) })
    }

    @Test("A dot in its line's colour marks every point of every line")
    func dotsMarkThePoints() throws {
        let harness = ChartHarness(lines: week)

        harness.draw()
        try #require(harness.dots.count == 14)

        for series in week.indices {
            let points = harness.polyline(of: harness.lineLayer(series))
            try #require(points.count == 7)
            for point in points {
                let dot = try #require(harness.dots.first {
                    abs($0.frame.midX - point.x) < 0.5 && abs($0.frame.midY - point.y) < 0.5
                })
                dot.layoutIfNeeded()
                #expect(dot.sublayers?.first?.backgroundColor == harness.chart.colors[series].cgColor)
                #expect(dot.backgroundColor == harness.chart.dots.color.cgColor)
            }
        }
    }

    /// The other tests turn the area fill off and set margins and a font.
    @Test("A chart with its default settings draws its data")
    func defaultSettings() throws {
        let chart = LineChart(frame: CGRect(x: 0, y: 0, width: 340, height: 240))
        chart.addLine([3, 4, 9])

        chart.layer.displayIfNeeded()
        let layers = try #require(chart.layer.sublayers)
        let texts = chart.subviews.compactMap { ($0 as? UILabel)?.text }

        #expect(texts.contains("9"))
        #expect(layers.compactMap { $0 as? DotCALayer }.count == 3)
        let lines = layers.compactMap { $0 as? CAShapeLayer }.filter { $0.strokeColor == chart.colors[0].cgColor }
        #expect(lines.count == 1 && lines.first?.path != nil)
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
        try harness.requireXLabelsNameTheirColumns(texts, endsMayMove: false)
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
        try harness.requireLines(toPlot: [[-40, 0, 40]])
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

    @Test("A chart emptied with clearAll() draws what is added next")
    func drawingAfterClearingAll() throws {
        let harness = ChartHarness(lines: week)
        harness.draw()
        harness.chart.clearAll()
        harness.flush()

        for line in week {
            harness.chart.addLine(line)
        }
        harness.flush()

        #expect(!harness.chart.isHidden && harness.chart.alpha == 1 && harness.chart.superview != nil)
        #expect(harness.xLabels.count == 7)
        try harness.requireLines(toPlot: week)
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
    func ownersViews() throws {
        let harness = ChartHarness(lines: week)
        harness.draw()
        let marker = UIView()
        let note = UILabel()
        harness.chart.addSubview(marker)
        harness.chart.addSubview(note)
        // Another shape and ten times the values, as in "Drawing new data replaces what was drawn before".
        let replacement: [[CGFloat]] = week.map { line in line.reversed().map { $0 * 10 } }
        let fresh = ChartHarness(lines: replacement)
        fresh.draw()

        harness.chart.clear()
        for line in replacement {
            harness.chart.addLine(line)
        }
        harness.flush()

        // The redraw itself happened, with the new data.
        try #require(harness.layout == fresh.layout)
        withKnownIssue("Drawing removes every subview, not only its labels") {
            #expect(marker.superview === harness.chart && note.superview === harness.chart)
        }
    }

    @Test("Without custom values the X labels number the columns", arguments: [3, 60])
    func defaultXLabels(columns: Int) throws {
        let harness = ChartHarness(lines: [(0 ..< columns).map { CGFloat($0) }], xLabels: [])

        harness.draw()

        // Three columns leave room for all of their labels.
        try #require(harness.xLabels.count >= (columns == 3 ? 3 : 2))
        let widths = harness.xLabels.map(\.frame.width)
        let hasWidths = widths.allSatisfy { $0 > 0 }
        // The known defect gives every label no width. Labels that have one must be readable ones.
        try #require(hasWidths || widths.allSatisfy { $0 == 0 })
        if hasWidths {
            try requireVisible(harness.xLabels, atLeast: 2)
            #expect(harness.xLabels.allSatisfy { $0.alpha == 1 && $0.frame.height >= $0.font.lineHeight })
            try requireFullWidth(harness.xLabels)
            #expect(overlappingNeighbours(harness.xLabels) == 0)
        }
        try harness.requireXLabelsNameTheirColumns((0 ..< columns).map { String($0) })
        withKnownIssue("The label width is measured from the custom values only, so it is zero") {
            #expect(hasWidths)
        }
    }
}
