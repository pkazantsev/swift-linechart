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
        "Whole thousands, millions, billions and trillions are shortened without extra digits",
        arguments: [
            (1_000, "1K"),
            (2_000, "2K"),
            (5_000, "5K"),
            (20_000, "20K"),
            (1_000_000, "1M"),
            (1_000_000_000, "1B"),
            (30_000_000_000, "30B"),
            (1_000_000_000_000, "1T")
        ]
    )
    func shortenedValues(value: Int, expected: String) throws {
        #expect(try topLabel(largest: CGFloat(value), shortened: true) == expected)
    }

    /// Up to 5 000 or 5 000 000 the ticks are half a thousand or half a million apart. The layout change keeps
    /// the default text size as it is, so all eleven are there.
    @Test(
        "A fraction of a thousand or million is shortened to its first decimal",
        arguments: [
            (5_000, 3, "1K5"),
            (5_000, 5, "2K5"),
            (5_000_000, 5, "2M5"),
            (5_000_000_000, 5, "2B5"),
            (5_000_000_000_000, 3, "1T5")
        ]
    )
    func shortenedFractions(largest: Int, tick: Int, expected: String) throws {
        let harness = ChartHarness(lines: [[0, CGFloat(largest)]])
        harness.chart.shortenBigNumsOnYAxis = true

        harness.draw()
        try #require(harness.yLabels.count == 11)
        #expect(harness.yTexts.dropFirst(tick).first == expected)
    }

    @Test("Ticks of 200 are written as 1K2, 1K4 and so on")
    func tenths() throws {
        let harness = ChartHarness(lines: [[0, 2_000]])
        harness.chart.shortenBigNumsOnYAxis = true
        harness.draw()
        #expect(harness.yTexts.contains("1K2"))
        #expect(harness.yTexts.contains("1K8"))
    }

    @Test("A range under one is written with the decimals its tick step needs")
    func smallRangesHaveDecimals() throws {
        let harness = ChartHarness(lines: [[0, 1]])
        harness.draw()
        try requireVisible(harness.yLabels, atLeast: 2)
        // Whole numbers would make the ticks read 0 0 0 0 0 1 1 1 1 1 1.
        #expect(harness.yTexts.allSatisfy { $0.count == 3 })
        #expect(harness.yTexts.first == "0.0")
        #expect(harness.yTexts.last == "1.0")
    }

    @Test(
        "No two Y labels read the same, and each says its tick",
        arguments: [(1.0, 1.0, 0.1, 1), (3.0, 3.0, 0.5, 1), (0.4, 1.0, 0.1, 1), (0.05, 1.0, 0.1, 1)]
    )
    func smallRangesHaveDistinctLabels(largest: Double, top: Double, step: Double, digits: Int) throws {
        let harness = ChartHarness(lines: [[0, CGFloat(largest)]])

        harness.draw()
        try requireVisible(harness.yLabels, atLeast: 2)
        // One label per height: a repeated text isn't a label drawn twice.
        try #require(Set(harness.yLabels.map(\.frame.minY)).count == harness.yLabels.count)
        #expect(Set(harness.yTexts).count == harness.yTexts.count)
        // A tick every `step`, from 0 to the top of the axis (the chart's domain reaches at least 1), each written with the decimals its step needs. A label
        // left out would leave the others distinct, so the whole list is compared.
        let ticks = (0...Int((top / step).rounded())).map { String(format: "%.\(digits)f", Double($0) * step) }
        #expect(harness.yTexts.sorted { (Double($0) ?? 0) < (Double($1) ?? 0) } == ticks, "\(harness.yTexts)")
        // Labels that differ must also say where they are, which leaving out repeats would not.
        try harness.requireLines(toPlot: [[0, CGFloat(largest)]])
    }

    @Test("A tick at zero is never written as minus zero", arguments: [(-0.05, 0.05), (-0.05, 0.0), (-0.3, 0.3)])
    func zeroHasNoSign(lowest: Double, highest: Double) throws {
        let harness = ChartHarness(lines: [[CGFloat(lowest), CGFloat(highest)]])
        harness.draw()
        try requireVisible(harness.yLabels, atLeast: 2)
        // "-0.5" is a value; "-0.0" and "-0.00" are zero with a sign.
        #expect(harness.yTexts.allSatisfy { text in !text.hasPrefix("-") || text.contains { "123456789".contains($0) } })
        // The zero tick is still there, written without a sign: a label left out would pass the check above.
        #expect(harness.yTexts.contains { Double($0) == 0 && !$0.hasPrefix("-") }, "\(harness.yTexts)")
    }

    @Test("Shortened ticks closer than a tenth of the suffix are written in full, so no two labels read the same")
    func fineTicksAreNotShortened() throws {
        // 30 ticks asked for in a tall chart, so none are thinned out and the step is 50.
        let harness = ChartHarness(lines: [[0, 1_500]], height: 1_200)
        harness.chart.shortenBigNumsOnYAxis = true
        harness.chart.y.grid.count = 30
        harness.draw()
        try requireVisible(harness.yLabels, atLeast: 20)
        #expect(Set(harness.yTexts).count == harness.yTexts.count, "\(harness.yTexts)")
        #expect(harness.yTexts.contains("1050"), "\(harness.yTexts)")
    }

    @Test("Ticks too fine for a suffix use the next smaller one: 50,000 apart is 1050K, not 1M1 twice")
    func fineTicksOfMillionsUseThousands() throws {
        let harness = ChartHarness(lines: [[0, 1_500_000]], height: 1_200)
        harness.chart.shortenBigNumsOnYAxis = true
        harness.chart.y.grid.count = 30
        harness.draw()
        try requireVisible(harness.yLabels, atLeast: 20)
        #expect(Set(harness.yTexts).count == harness.yTexts.count, "\(harness.yTexts)")
        #expect(harness.yTexts.contains("1050K") && harness.yTexts.contains("1100K"), "\(harness.yTexts)")
    }

    @Test("Ticks 0.05 apart are written with two decimals")
    func hundredths() throws {
        // 20 ticks asked for in a tall chart, so none are thinned out and the step is 0.05.
        let harness = ChartHarness(lines: [[0, 1]], height: 1_200)
        harness.chart.y.grid.count = 20
        harness.draw()
        try requireVisible(harness.yLabels, atLeast: 15)
        #expect(harness.yTexts.contains("0.05"), "\(harness.yTexts)")
        #expect(Set(harness.yTexts).count == harness.yTexts.count, "\(harness.yTexts)")
    }

    @Test("Whole numbers beyond what a Float holds are exact")
    func bigWholeNumbersAreExact() throws {
        // A Float keeps 24 bits: 30,000,000,000 became 30000001024 when the value went through one.
        let harness = ChartHarness(lines: [[0, 100_000_000_000]])
        harness.draw()
        try requireVisible(harness.yLabels, atLeast: 5)
        #expect(harness.yTexts.contains("30000000000"), "\(harness.yTexts)")
        #expect(harness.yTexts.allSatisfy { $0 == "0" || (["1", "2", "3", "4", "5", "6", "7", "8", "9"].contains($0.first) && $0.dropFirst().allSatisfy { $0 == "0" }) }, "\(harness.yTexts)")
    }

    @Test("A value too large for an Int is written in full, without a crash or digits that aren't there")
    func hugeValues() throws {
        let harness = ChartHarness(lines: [[0, 1e24]])
        harness.chart.shortenBigNumsOnYAxis = true
        harness.draw()
        try requireVisible(harness.yLabels, atLeast: 2)
        // From 10^15 up values are written in full, whole numbers, from the shortest digits that give the value back (a
        // Double holds 17 at most), then zeros: not the digits of the nearest binary number (10^23 as
        // 99999999999999991611392). The ticks carry the error of working them out (3 x 10^23 comes out a hair low).
        #expect(harness.yTexts.allSatisfy { label in label.allSatisfy(\.isNumber) && label.reversed().drop { $0 == "0" }.count <= 17 }, "\(harness.yTexts)")
        #expect(harness.yTexts.contains("100000000000000000000000"), "\(harness.yTexts)")
        // Each label is its own tick, not one text repeated: the k-th is k x 10^23, give or take the error of the ticks.
        let values = harness.yTexts.compactMap(Double.init).sorted()
        try #require(values.count == harness.yTexts.count && values.count >= 5)
        for (index, value) in values.enumerated() {
            #expect(abs(value - Double(index) * 1e23) <= 1e15 * 1e8, "\(harness.yTexts)")
        }
        #expect((harness.yTexts.last?.count ?? 0) > 15, "\(harness.yTexts)")
    }
}
