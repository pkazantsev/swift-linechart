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

    @Test("Tapping a column reports it with each line's value", arguments: 0 ..< 7)
    func tapOnColumn(_ column: Int) {
        let harness = drawn(columns: 7)
        let x = harness.x(ofColumn: column)

        harness.tap(atX: x)

        #expect(harness.delegate.selections.map(\.column) == [column])
        #expect(harness.delegate.selections.map(\.yValues) == [[CGFloat(column), 1]])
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
        let column = harness.delegate.selections[0].column
        // The touch is a few columns' width left of the first one.
        try #require((-3 ... 0).contains(column))
        withKnownIssue("Only the upper bound is clamped: the delegate gets a negative column") {
            #expect(column == 0)
        }
    }

    @Test("With many columns a tap still selects the column under it")
    func tapWithManyColumns() throws {
        let harness = drawn(columns: 92)
        // Where the dots of column 60 are, which is where the finger would go.
        let columns = Set(harness.dots.map(\.frame.midX)).sorted()
        try #require(columns.count == 92)
        let x = columns[60]

        harness.tap(atX: x)

        try #require(harness.delegate.selections.count == 1)
        let column = harness.delegate.selections[0].column
        // The touch scale is slightly too steep, so the error is a column or two to the right.
        try #require((60 ... 62).contains(column))
        withKnownIssue("Touches are converted with a narrower scale than the one columns are drawn with") {
            #expect(column == 60)
        }
    }

    @Test("Selecting without calling the delegate stays quiet")
    func selectionWithoutDelegateCall() throws {
        let harness = drawn(columns: 7)

        harness.chart.selectDataPoint(atIndex: 2, callDelegate: false)

        let columns = harness.delegate.selections.map(\.column)
        try #require(columns.isEmpty || columns == [2])
        withKnownIssue("callDelegate is ignored") {
            #expect(columns.isEmpty)
        }
    }

    @Test("The selected column's dots grow until it is deselected")
    func selectedDots() {
        let harness = drawn(columns: 3)
        harness.chart.dots.outerRadius = 8
        harness.chart.dots.outerRadiusHighlighted = 12
        harness.draw()

        /// Dot widths, left to right: two lines, so two dots per column.
        func widths() -> [CGFloat] {
            harness.dots.sorted { $0.frame.midX < $1.frame.midX }.map(\.frame.width)
        }
        harness.chart.selectDataPoint(atIndex: 1)
        let selected = widths()
        harness.chart.deselectDataPoint(atIndex: 1)
        let deselected = widths()

        #expect(selected == [8, 8, 12, 12, 8, 8])
        #expect(deselected == [8, 8, 8, 8, 8, 8])
    }

    @Test("Dragging across the chart shows a line at the finger")
    func highlightLine() throws {
        let harness = drawn(columns: 7)

        harness.drag(toX: 150)
        let line = try #require(harness.chart.layer.sublayers?
            .compactMap { $0 as? CAShapeLayer }
            .first { $0.strokeColor == harness.chart.highlightLine.color.cgColor })

        let box = line.convert(try #require(line.path?.boundingBoxOfPath), to: harness.chart.layer)
        try #require(box.midX == 150 && box.width == 0)
        withKnownIssue("The path only moves between the two ends and never adds a segment") {
            #expect(box.height > 0)
        }
    }
}
