import Testing
import UIKit
@testable import LineChart

@MainActor
@Suite("Selecting a column")
struct SelectionTests {
    private func drawn(columns: Int) -> ChartHarness {
        let harness = ChartHarness(lines: [(0 ..< columns).map { CGFloat($0) }, Array(repeating: 1, count: columns)])
        harness.draw()
        return harness
    }

    @Test("Tapping a column reports it, where it is and each line's value", arguments: 0 ..< 7)
    func tapOnColumn(_ column: Int) throws {
        let harness = drawn(columns: 7)
        try #require(harness.dotColumns.count == 7)
        let x = harness.dotColumns[column]

        harness.tap(atX: x)

        try #require(harness.delegate.selections.count == 1)
        let selection = harness.delegate.selections[0]
        #expect(selection.column == column)
        #expect(selection.yValues == [CGFloat(column), 1])
        // The app points its popover there.
        #expect(abs(selection.x - x) < 0.5)
    }

    @Test("A tap between two columns selects and highlights the nearer one", arguments: [-0.3, 0.3])
    func tapBetweenColumns(fromColumnThree: CGFloat) throws {
        let harness = drawn(columns: 7)
        harness.chart.dots.outerRadius = 8
        harness.chart.dots.outerRadiusHighlighted = 12
        harness.draw()
        try #require(harness.dotColumns.count == 7)
        let column = harness.dotColumns[3]
        let step = harness.dotColumns[1] - harness.dotColumns[0]

        harness.tap(atX: column + fromColumnThree * step)

        try #require(harness.delegate.selections.count == 1)
        #expect(harness.delegate.selections[0].column == 3)
        // The column's position, not the finger's.
        #expect(abs(harness.delegate.selections[0].x - column) < 0.5)
        // Left to right, two lines: two dots per column.
        #expect(harness.dots.map(\.frame.width) == [8, 8, 8, 8, 8, 8, 12, 12, 8, 8, 8, 8, 8, 8])
    }

    @Test("A tap selects its column when dots are turned off")
    func tapWithoutDots() throws {
        let harness = drawn(columns: 7)
        try #require(harness.dotColumns.count == 7)
        let x = harness.dotColumns[4]
        harness.chart.dots.visible = false
        harness.draw()
        try #require(harness.dots.isEmpty)

        harness.tap(atX: x)

        #expect(harness.delegate.selections.map(\.column) == [4])
    }

    @Test("A finger moving across the chart selects each column it reaches")
    func dragging() throws {
        let harness = drawn(columns: 7)
        try #require(harness.dotColumns.count == 7)

        for x in harness.dotColumns {
            harness.drag(toX: x)
        }

        #expect(harness.delegate.selections.map(\.column) == Array(0 ..< 7))
    }

    @Test("Selecting past either end reports the values of the nearest column", arguments: [(-1, 0), (7, 6)])
    func selectionPastTheEnds(index: Int, nearest: Int) throws {
        let harness = drawn(columns: 7)
        try #require(harness.dotColumns.count == 7)

        harness.chart.selectDataPoint(atIndex: index)

        try #require(harness.delegate.selections.count == 1)
        let selection = harness.delegate.selections[0]
        #expect(selection.yValues == [CGFloat(nearest), 1])
        // The position is the nearest column's, or where that index would be if the columns carried on.
        let column = harness.dotColumns[nearest]
        let step = harness.dotColumns[1] - harness.dotColumns[0]
        let carriedOn = column + CGFloat(index - nearest) * step
        #expect(abs(selection.x - column) < 0.5 || abs(selection.x - carriedOn) < 0.5)
    }

    @Test("A touch on a cleared chart selects nothing")
    func tapWithoutData() {
        let harness = drawn(columns: 7)
        harness.chart.clear()
        harness.flush()

        harness.tap(atX: 150)
        harness.drag(toX: 150)

        #expect(harness.delegate.selections.isEmpty)
    }

    @Test("A touch event without a touch selects nothing")
    func eventWithoutTouch() {
        let harness = drawn(columns: 7)

        harness.chart.touchesEnded([], with: nil)
        harness.chart.touchesMoved([], with: nil)

        #expect(harness.delegate.selections.isEmpty)
    }

    @Test("The chart doesn't keep its delegate alive")
    func weakDelegate() {
        let chart = LineChart(frame: .zero)
        weak var released: DelegateSpy?
        do {
            let delegate = DelegateSpy()
            chart.delegate = delegate
            released = delegate
        }

        #expect(released == nil)
        #expect(chart.delegate == nil)
    }

    @Test("Tapping right of the plot selects the last column")
    func tapRightOfPlot() {
        let harness = drawn(columns: 31)

        harness.tap(atX: harness.chart.bounds.maxX - 1)

        #expect(harness.delegate.selections.map(\.column) == [30])
    }

    @Test("Tapping left of the plot, on the Y labels, selects the first column")
    func tapLeftOfPlot() throws {
        let harness = drawn(columns: 31)

        harness.tap(atX: 2)

        try #require(harness.delegate.selections.count == 1)
        let selection = harness.delegate.selections[0]
        try #require(harness.dotColumns.count == 31)
        #expect(selection.column == 0)
        // The popover is anchored at the position, so the first column's index needs the first column's position.
        #expect(abs(selection.x - harness.dotColumns[0]) < 0.5)
    }

    @Test("With many columns a tap still selects the column under it")
    func tapWithManyColumns() throws {
        let harness = drawn(columns: 92)
        // The finger goes where column 60 is drawn.
        try #require(harness.dotColumns.count == 92)
        let x = harness.dotColumns[60]

        harness.tap(atX: x)

        try #require(harness.delegate.selections.count == 1)
        #expect(harness.delegate.selections[0].column == 60)
    }

    /// A chart too narrow for its margins draws its columns right to left (a limitation of the layout); a tap still
    /// selects the column drawn under it.
    @Test("A tap on a chart drawn backwards selects the column under it", arguments: [0, 2])
    func tapOnChartDrawnBackwards(_ column: Int) throws {
        let harness = ChartHarness(
            lines: [[0, 100, 50]],
            xLabels: ["12/28", "12/29", "12/30"],
            width: 90,
            height: 240,
            contentSize: .accessibilityExtraExtraLarge
        )
        harness.chart.x.axis.inset = 15
        harness.chart.y.axis.inset = 15
        harness.draw()
        let columns = harness.polyline(of: harness.lineLayer(0)).map(\.x)
        try #require(columns.count == 3)
        try #require(columns[0] > columns[2])

        harness.tap(atX: columns[column])

        #expect(harness.delegate.selections.map(\.column) == [column])
    }

    @Test("Selecting without calling the delegate stays quiet")
    func selectionWithoutDelegateCall() throws {
        let harness = drawn(columns: 3)
        harness.chart.dots.outerRadius = 8
        harness.chart.dots.outerRadiusHighlighted = 12
        harness.draw()

        harness.chart.selectDataPoint(atIndex: 2, callDelegate: false)

        // The column is selected either way.
        #expect(harness.dots.map(\.frame.width) == [8, 8, 8, 8, 12, 12])
        let columns = harness.delegate.selections.map(\.column)
        try #require(columns.isEmpty || columns == [2])
        withKnownIssue("callDelegate is ignored") {
            #expect(columns.isEmpty)
        }
    }

    @Test("The selected column's dots grow, circle and all, until it is deselected")
    func selectedDots() {
        let harness = drawn(columns: 3)
        harness.chart.dots.outerRadius = 8
        harness.chart.dots.outerRadiusHighlighted = 12
        harness.chart.dots.innerRadius = 4
        harness.chart.dots.innerRadiusHighlighted = 6
        harness.draw()
        /// Each dot's width and its inner circle's, left to right: two lines, so two dots per column.
        func sizes() -> [[CGFloat]] {
            harness.dots.map { dot in
                dot.layoutIfNeeded()
                return [dot.frame.width, dot.sublayers?.last?.frame.width ?? 0]
            }
        }
        let plain: [CGFloat] = [8, 4]
        let large: [CGFloat] = [12, 6]

        harness.chart.selectDataPoint(atIndex: 1)
        let selected = sizes()
        harness.chart.deselectDataPoint(atIndex: 1)
        let deselected = sizes()

        #expect(selected == [plain, plain, large, large, plain, plain])
        #expect(deselected == Array(repeating: plain, count: 6))
    }

    @Test("Selecting another column returns the last one's dots to their size")
    func selectingAnother() {
        let harness = drawn(columns: 3)
        harness.chart.dots.outerRadius = 8
        harness.chart.dots.outerRadiusHighlighted = 12
        harness.draw()

        harness.chart.selectDataPoint(atIndex: 1)
        harness.chart.selectDataPoint(atIndex: 2)

        // Left to right, two lines: two dots per column.
        #expect(harness.dots.map(\.frame.width) == [8, 8, 8, 8, 12, 12])
    }

    /// The app adds a view to the chart, which lays it out again, to anchor its popover on a selection.
    @Test("Laying the chart out again doesn't undo a selection")
    func selectionSurvivesLayout() {
        let harness = drawn(columns: 3)
        harness.chart.dots.outerRadius = 8
        harness.chart.dots.outerRadiusHighlighted = 12
        harness.draw()
        harness.chart.selectDataPoint(atIndex: 1)

        harness.chart.addSubview(UIView())
        harness.flush()

        #expect(harness.dots.map(\.frame.width) == [8, 8, 12, 12, 8, 8])
    }

    /// Not an appearance change: UIKit itself redraws the chart for one of those.
    @Test("A change of width class keeps the selection")
    func selectionSurvivesTraitChange() throws {
        let harness = drawn(columns: 3)
        harness.chart.dots.outerRadius = 8
        harness.chart.dots.outerRadiusHighlighted = 12
        harness.draw()
        harness.chart.selectDataPoint(atIndex: 1)

        harness.setContentSize(.large, widthClass: .compact)
        harness.flush()

        try #require(harness.chart.traitCollection.horizontalSizeClass == .compact)
        #expect(harness.dots.map(\.frame.width) == [8, 8, 12, 12, 8, 8])
    }

    @Test("The finger line follows the finger and stays on the plot")
    func highlightLinePosition() throws {
        let harness = drawn(columns: 7)
        let firstColumn = try #require(harness.dotColumns.first)
        let rightEdge = harness.chart.bounds.width - harness.chart.x.axis.inset
        /// Where the line is after the finger moves to `x`.
        func line(at x: CGFloat) throws -> CGFloat {
            harness.drag(toX: x)
            let layer = try #require(harness.highlightLine)
            return layer.convert(try #require(layer.path?.boundingBoxOfPath), to: harness.chart.layer).midX
        }

        #expect(try abs(line(at: 150) - 150) < 0.5)
        #expect(try abs(line(at: 200) - 200) < 0.5)
        #expect(try abs(line(at: 0) - firstColumn) < 0.5)
        let atTheRight = try line(at: harness.chart.bounds.width)
        #expect(atTheRight <= rightEdge && atTheRight >= harness.dotColumns[6])
    }

    @Test("Dragging across the chart shows a line at the finger")
    func highlightLine() throws {
        let harness = drawn(columns: 7)
        var reachesDown: [Bool] = []

        // The first drag creates the line and the others move it.
        for x: CGFloat in [150, 200, 120] {
            harness.drag(toX: x)
            let line = try #require(harness.highlightLine)

            let box = line.convert(try #require(line.path?.boundingBoxOfPath), to: harness.chart.layer)
            try #require(abs(box.midX - x) < 0.5 && box.width == 0)
            // Most of the way down the plot, and not beyond the chart.
            reachesDown.append(box.height > 100 && box.minY >= 0 && box.maxY <= harness.chart.bounds.maxY)
        }

        // A line that shows for the first drag only is not a fix.
        try #require(reachesDown.allSatisfy { $0 } || reachesDown.allSatisfy { !$0 })
        withKnownIssue("The path only moves between the two ends and never adds a segment") {
            #expect(reachesDown.allSatisfy { $0 })
        }
    }

    @Test("The finger line can be turned off")
    func highlightLineOff() {
        let harness = drawn(columns: 7)
        harness.chart.highlightLine.visible = false

        harness.drag(toX: 150)

        #expect(harness.highlightLine == nil)
        #expect(harness.delegate.selections.count == 1)
    }

    @Test("The line leaves with the finger")
    func highlightLineRemoval() throws {
        let harness = drawn(columns: 7)
        harness.drag(toX: 150)
        try #require(harness.highlightLine != nil)

        harness.tap(atX: 150)

        #expect(harness.highlightLine == nil)
    }

    @Test("A redraw removes a line left from a second drag")
    func highlightLineAfterRedraw() throws {
        let harness = drawn(columns: 7)
        harness.drag(toX: 150)
        harness.draw()
        try #require(harness.highlightLine == nil)
        harness.drag(toX: 150)
        try #require(harness.highlightLine != nil)

        harness.draw()

        withKnownIssue("A line that is used again is no longer tracked for removal") {
            #expect(harness.highlightLine == nil)
        }
    }
}
