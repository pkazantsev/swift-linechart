import Testing
import UIKit
@testable import LineChart

@MainActor
@Suite("Y axis values")
struct YAxisFormattingTests {
    private func topLabel(largest: CGFloat, shortened: Bool) -> String? {
        let harness = ChartHarness(lines: [[0, largest]])
        harness.chart.shortenBigNumsOnYAxis = shortened
        harness.draw()
        return harness.yTexts.last
    }

    @Test("Values are written in full unless shortening is on", arguments: [1_000, 20_000])
    func fullValues(_ value: Int) {
        #expect(topLabel(largest: CGFloat(value), shortened: false) == String(value))
    }

    @Test("Values below a thousand are not shortened")
    func smallValuesStayWhole() {
        #expect(topLabel(largest: 600, shortened: true) == "600")
    }

    @Test(
        "Whole thousands and millions are shortened without extra digits",
        arguments: [(1_000, "1K"), (2_000, "2K"), (5_000, "5K"), (20_000, "20K"), (1_000_000, "1M")]
    )
    func shortenedValues(value: Int, expected: String) {
        withKnownIssue("The digit after the suffix repeats the leading digit: 20 000 is written 20K2") {
            #expect(topLabel(largest: CGFloat(value), shortened: true) == expected)
        }
    }

    @Test("No two Y labels read the same", arguments: [1, 3])
    func smallRangesHaveDistinctLabels(largest: Int) {
        let harness = ChartHarness(lines: [[0, CGFloat(largest)]])

        harness.draw()

        withKnownIssue("Tick values below one apart are rounded to whole numbers when written") {
            #expect(Set(harness.yTexts).count == harness.yTexts.count)
        }
    }
}
