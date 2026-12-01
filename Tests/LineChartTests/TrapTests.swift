import Testing
import UIKit
@testable import LineChart

/// Inputs that currently stop or hang the process, so they can't run even as known issues.
/// Enable each one together with its fix, and add there what the chart should then show: these only
/// check that the process survives.
@MainActor
@Suite("Inputs that must not crash or hang")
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
        // The delegate must still be alive for the chart to work out where the column is.
        withExtendedLifetime(harness.delegate) {
            harness.chart.selectDataPoint(atIndex: 0)
        }
    }

    @Test("A touch before the first draw", .disabled("Traps: the X scale is still nil"))
    func touchBeforeDrawing() {
        ChartHarness(lines: [[1, 2]]).tap(atX: 100)
    }

    @Test("A Y grid count of zero", .disabled("Traps: a tick that isn't a number is converted to an integer"))
    func zeroYGridCount() {
        let harness = ChartHarness(lines: [[1, 5, 2]])
        harness.chart.y.grid.count = 0
        harness.draw()
    }

    @Test("An X grid count of zero", .disabled("Never returns: the X grid steps through values that aren't numbers"))
    func zeroXGridCount() {
        let harness = ChartHarness(lines: [[1, 5, 2]])
        harness.chart.x.grid.count = 0
        harness.draw()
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
