import Testing
import UIKit
@testable import LineChart

@MainActor
@Suite("Y axis values")
struct YAxisFormattingTests {
    private func topLabel(largest: CGFloat, shortened: Bool) throws -> String {
        let harness = ChartHarness(lines: [[0, largest]])
        harness.chart.shortenBigNumsOnYAxis = shortened
        harness.draw()
        try requireVisible(harness.yLabels, atLeast: 2)
        return try #require(harness.yTexts.last)
    }

    @Test("Values are written in full unless shortening is on", arguments: [1_000, 20_000])
    func fullValues(_ value: Int) throws {
        #expect(try topLabel(largest: CGFloat(value), shortened: false) == String(value))
    }

    @Test("Values below a thousand are not shortened")
    func smallValuesStayWhole() throws {
        #expect(try topLabel(largest: 600, shortened: true) == "600")
    }

    @Test(
        "Whole thousands and millions are shortened without extra digits",
        arguments: [
            (1_000, "1K", "1K1"),
            (2_000, "2K", "2K2"),
            (5_000, "5K", "5K5"),
            (20_000, "20K", "20K2"),
            (1_000_000, "1M", "1M1")
        ]
    )
    func shortenedValues(value: Int, expected: String, defect: String) throws {
        let label = try topLabel(largest: CGFloat(value), shortened: true)

        // Anything but the right text or the known wrong one is a new failure.
        try #require(label == expected || label == defect)
        withKnownIssue("The digit after the suffix repeats the leading digit") {
            #expect(label == expected)
        }
    }

    /// Up to 5 000 or 5 000 000 the ticks are half a thousand or half a million apart. The layout change keeps
    /// the default text size as it is, so all eleven are there.
    @Test(
        "A fraction of a thousand or million is shortened to its first decimal",
        arguments: [
            (5_000, 3, ["1K5", "1.5K"], "1K2"),
            (5_000_000, 5, ["2M5", "2.5M"], "2M3")
        ]
    )
    func shortenedFractions(largest: Int, tick: Int, accepted: [String], defect: String) throws {
        let harness = ChartHarness(lines: [[0, CGFloat(largest)]])
        harness.chart.shortenBigNumsOnYAxis = true

        harness.draw()
        try #require(harness.yLabels.count == 11)
        let label = try #require(harness.yTexts.dropFirst(tick).first)

        try #require(accepted.contains(label) || label == defect)
        withKnownIssue("The digit after the suffix is not the first decimal") {
            #expect(accepted.contains(label))
        }
    }

    @Test(
        "No two Y labels read the same",
        arguments: [
            (1, ["0", "0", "0", "0", "0", "1", "1", "1", "1", "1", "1"]),
            (3, ["0", "1", "1", "2", "2", "3", "3"])
        ]
    )
    func smallRangesHaveDistinctLabels(largest: Int, defect: [String]) throws {
        let harness = ChartHarness(lines: [[0, CGFloat(largest)]])

        harness.draw()
        try requireVisible(harness.yLabels, atLeast: 2)
        // One label per height: a repeated text isn't a label drawn twice.
        try #require(Set(harness.yLabels.map(\.frame.minY)).count == harness.yLabels.count)
        let distinct = Set(harness.yTexts).count == harness.yTexts.count
        // Any other repetition than the known one is a new failure.
        try #require(distinct || harness.yTexts == defect)
        // Labels that differ must also say where they are, which leaving out repeats would not.
        if distinct {
            try harness.requireLines(toPlot: [[0, CGFloat(largest)]])
        }

        withKnownIssue("Tick values less than one apart are rounded to whole numbers when written") {
            #expect(distinct)
        }
    }
}
