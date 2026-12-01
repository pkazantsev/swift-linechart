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

    @Test("Tapping right of the chart selects the last column")
    func tapRightOfChart() {
        let harness = drawn(columns: 31)

        harness.tap(atX: harness.chart.bounds.maxX - 1)

        #expect(harness.delegate.selections.map(\.column) == [30])
    }

    @Test("Tapping left of the chart, on the Y labels, selects the first column")
    func tapLeftOfChart() {
        let harness = drawn(columns: 31)

        harness.tap(atX: 2)

        withKnownIssue("Only the upper bound is clamped: the delegate gets a negative column") {
            #expect(harness.delegate.selections.map(\.column) == [0])
        }
    }

    @Test("With many columns a tap still selects the column under it")
    func tapWithManyColumns() {
        let harness = drawn(columns: 92)
        let x = harness.x(ofColumn: 90)

        harness.tap(atX: x)

        withKnownIssue("Touches are converted with a narrower scale than the one columns are drawn with") {
            #expect(harness.delegate.selections.map(\.column) == [90])
        }
    }

    @Test("Selecting without calling the delegate stays quiet")
    func selectionWithoutDelegateCall() {
        let harness = drawn(columns: 7)

        harness.chart.selectDataPoint(atIndex: 2, callDelegate: false)

        withKnownIssue("callDelegate is ignored") {
            #expect(harness.delegate.selections.isEmpty)
        }
    }

    @Test("The selected column's dots grow until it is deselected")
    func selectedDots() {
        let harness = drawn(columns: 3)
        harness.chart.dots.outerRadius = 8
        harness.chart.dots.outerRadiusHighlighted = 12
        harness.draw()

        harness.chart.selectDataPoint(atIndex: 1)
        let selected = harness.dots.map(\.frame.width)
        harness.chart.deselectDataPoint(atIndex: 1)
        let deselected = harness.dots.map(\.frame.width)

        #expect(selected == [8, 12, 8, 8, 12, 8])
        #expect(deselected == [8, 8, 8, 8, 8, 8])
    }

    @Test("Dragging across the chart shows a line at the finger")
    func highlightLine() throws {
        let harness = drawn(columns: 7)

        harness.drag(toX: 150)
        let line = try #require(harness.chart.layer.sublayers?
            .compactMap { $0 as? CAShapeLayer }
            .first { $0.strokeColor == harness.chart.highlightLine.color.cgColor })

        withKnownIssue("The path only moves between the two ends and never adds a segment") {
            #expect((line.path?.boundingBoxOfPath.height ?? 0) > 0)
        }
    }
}
