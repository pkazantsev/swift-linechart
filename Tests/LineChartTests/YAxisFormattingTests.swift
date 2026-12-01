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

    @Test("No two Y labels read the same", arguments: [1, 3])
    func smallRangesHaveDistinctLabels(largest: Int) throws {
        let harness = ChartHarness(lines: [[0, CGFloat(largest)]])

        harness.draw()
        try requireVisible(harness.yLabels, atLeast: 2)
        try #require(harness.yTexts.first == "0")
        try #require(harness.yTexts.last == String(largest))
        // One label per height: a repeated text isn't a label drawn twice.
        try #require(Set(harness.yLabels.map(\.frame.minY)).count == harness.yLabels.count)
        // Whole numbers that never go down: anything else isn't the rounding.
        let numbers = harness.yTexts.compactMap { Int($0) }
        try #require(numbers.count == harness.yTexts.count && numbers == numbers.sorted())

        withKnownIssue("Tick values less than one apart are rounded to whole numbers when written") {
            #expect(Set(harness.yTexts).count == harness.yTexts.count)
        }
    }
}
