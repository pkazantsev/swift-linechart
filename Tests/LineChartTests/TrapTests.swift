import Testing
import UIKit
@testable import LineChart

/// Inputs that currently stop the process, so they can't run even as known issues.
/// Enable each one together with its fix.
@MainActor
@Suite("Inputs that must not trap")
struct TrapTests {
    @Test("A single data point", .disabled("Traps: the X tick step is zero"))
    func singlePoint() {
        ChartHarness(lines: [[5]]).draw()
    }

    @Test("No lines at all", .disabled("Traps: the X ticks are force unwrapped before they exist"))
    func noLines() {
        ChartHarness(lines: []).draw()
    }

    @Test("Cleared before it was ever drawn", .disabled("Traps: the X ticks are force unwrapped before they exist"))
    func clearedBeforeDrawing() {
        let harness = ChartHarness(lines: [[1, 2]])
        harness.chart.clearAll()
        harness.draw()
    }

    @Test("Selecting a column before the first draw", .disabled("Traps: the X scale is still nil"))
    func selectionBeforeDrawing() {
        let harness = ChartHarness(lines: [[1, 2]])
        harness.chart.selectDataPoint(atIndex: 0)
        // The delegate must still be alive for the chart to work out where the column is.
        #expect(harness.delegate.selections.count == 1)
    }

    @Test("An empty line", .disabled("Traps: the maximum of no values is force unwrapped"))
    func emptyLine() {
        ChartHarness(lines: [[]]).draw()
    }

    @Test("More lines than there are colours", .disabled("Traps: index out of range"))
    func elevenLines() {
        ChartHarness(lines: Array(repeating: [1, 2], count: 11)).draw()
    }

    @Test("Fewer X labels than columns", .disabled("Traps: index out of range"))
    func missingXLabels() {
        ChartHarness(lines: [[1, 2, 3]], xLabels: ["a"]).draw()
    }
}
