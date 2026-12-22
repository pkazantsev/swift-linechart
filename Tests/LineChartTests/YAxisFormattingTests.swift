import Testing
import UIKit
@testable import LineChart

/// Each number followed by `count` zeros: `withZeros([1, -2], 3)` is `["1000", "-2000"]`.
private func withZeros(_ numbers: [Int], _ count: Int) -> [String] {
    numbers.map { "\($0)" + String(repeating: "0", count: count) }
}

/// The tests of a range compare its whole list of Y labels, bottom to top, so a label left out, repeated or written
/// another way fails them; the first three check how one value, the top one, is written. Every label must also be wide
/// enough for its text: the room for the labels is measured with the same formatting. Small ranges are checked with the
/// shortening on, as the reports draw them, and off.
@MainActor
@Suite("Y axis values")
struct YAxisFormattingTests {
    private func topLabel(largest: CGFloat, shortened: Bool) throws -> String {
        let harness = ChartHarness(lines: [[0, largest]])
        harness.chart.shortenBigNumsOnYAxis = shortened
        harness.draw()
        try requireVisible(harness.yLabels, atLeast: 2)
        try requireFullWidth(harness.yLabels)
        return try #require(harness.yTexts.last)
    }

    /// The Y labels of a chart of one line from `lowest` to `largest`, bottom to top. `tickCount` asks for more ticks; give
    /// it a tall `height` so none are thinned out.
    private func yLabels(
        from lowest: CGFloat = 0,
        to largest: CGFloat,
        shortened: Bool = false,
        tickCount: CGFloat? = nil,
        height: CGFloat = 240,
        locale: Locale? = nil
    ) throws -> [String] {
        let harness = ChartHarness(lines: [[lowest, largest]], height: height)
        harness.chart.shortenBigNumsOnYAxis = shortened
        if let locale {
            harness.chart.locale = locale
        }
        if let tickCount {
            harness.chart.y.grid.count = tickCount
        }
        harness.draw()
        try requireVisible(harness.yLabels, atLeast: 2)
        try requireFullWidth(harness.yLabels)
        return harness.yTexts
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

    /// Up to 5 000, 5 000 000 and so on the ticks are half a unit (a thousand, a million...) apart. The layout change keeps
    /// the default text size as it is, so all eleven are there.
    @Test(
        "Halves of a thousand, million, billion and trillion are written with their first decimal",
        arguments: [(5e3, "", "K"), (5e6, "K", "M"), (5e9, "M", "B"), (5e12, "B", "T")]
    )
    func shortenedFractions(largest: Double, below: String, suffix: String) throws {
        let halves = (2...10).map { "\($0 / 2)\(suffix)" + ($0 % 2 == 1 ? "5" : "") }
        #expect(try yLabels(to: CGFloat(largest), shortened: true) == ["0", "500" + below] + halves)
    }

    @Test("Ticks of 200 are written as 1K2, 1K4 and so on")
    func tenths() throws {
        #expect(try yLabels(to: 2_000, shortened: true) == ["0", "200", "400", "600", "800", "1K", "1K2", "1K4", "1K6", "1K8", "2K"])
    }

    @Test("A range under one is written with the decimals its tick step needs", arguments: [false, true])
    func smallRangesHaveDecimals(shortened: Bool) throws {
        // Whole numbers would make the ticks read 0 0 0 0 0 1 1 1 1 1 1.
        #expect(try yLabels(to: 1, shortened: shortened) == ["0.0", "0.1", "0.2", "0.3", "0.4", "0.5", "0.6", "0.7", "0.8", "0.9", "1.0"])
    }

    @Test("A chart writes its decimals in the device's locale unless told otherwise")
    func deviceLocaleByDefault() {
        #expect(LineChart(frame: .zero).locale == .autoupdatingCurrent)
    }

    /// The other tests run in US English; the app is also used where the decimal separator is a comma.
    @Test("Decimals use the separator of the chart's locale", arguments: ["ru_RU", "fr_FR"])
    func decimalSeparator(identifier: String) throws {
        let labels = try yLabels(to: 1, shortened: true, locale: Locale(identifier: identifier))
        #expect(labels == ["0,0", "0,1", "0,2", "0,3", "0,4", "0,5", "0,6", "0,7", "0,8", "0,9", "1,0"])
    }

    @Test(
        "No two Y labels read the same, and each says its tick",
        arguments: [false, true], [(1.0, 1.0, 0.1, 1), (3.0, 3.0, 0.5, 1), (0.4, 1.0, 0.1, 1), (0.05, 1.0, 0.1, 1)]
    )
    func smallRangesHaveDistinctLabels(shortened: Bool, range: (largest: Double, top: Double, step: Double, digits: Int)) throws {
        let (largest, top, step, digits) = range
        let harness = ChartHarness(lines: [[0, CGFloat(largest)]])
        harness.chart.shortenBigNumsOnYAxis = shortened

        harness.draw()
        try requireVisible(harness.yLabels, atLeast: 2)
        try requireFullWidth(harness.yLabels)
        // One label per height: a repeated text isn't a label drawn twice.
        try #require(Set(harness.yLabels.map(\.frame.minY)).count == harness.yLabels.count)
        // A tick every `step`, from 0 to the top of the axis (the chart's domain reaches at least 1), each written with the
        // decimals its step needs.
        let ticks = (0...Int((top / step).rounded())).map { String(format: "%.\(digits)f", Double($0) * step) }
        #expect(harness.yTexts == ticks)
        // Labels that differ must also say where they are, which leaving out repeats would not.
        try harness.requireLines(toPlot: [[0, CGFloat(largest)]])
    }

    /// The domain reaches at least 1. For a range starting just below zero the lowest tick is minus zero (-0.05 / 0.1
    /// rounds up to -0). Further down, the tick at zero is worked out as the lowest tick plus k steps (a fused multiply-add)
    /// and can miss zero by a hair: from -0.65 it is -0.6 + 3 x 0.2, about -5.6e-17, which is written as zero too. -0.3 to
    /// 0.3 has negative ticks below a zero that comes out as a plain 0.
    @Test(
        "A tick at zero is never written as minus zero",
        arguments: [false, true], [
            (-0.05, 0.05, ["0.0", "0.1", "0.2", "0.3", "0.4", "0.5", "0.6", "0.7", "0.8", "0.9", "1.0"]),
            (-0.05, 0.0, ["0.0", "0.1", "0.2", "0.3", "0.4", "0.5", "0.6", "0.7", "0.8", "0.9", "1.0"]),
            // -0.3 / 0.1 is a hair above -3 in floating point; the lowest tick is still -0.3.
            (-0.3, 0.3, ["-0.3", "-0.2", "-0.1", "0.0", "0.1", "0.2", "0.3", "0.4", "0.5", "0.6", "0.7", "0.8", "0.9", "1.0"]),
            (-0.65, 0.5, ["-0.6", "-0.4", "-0.2", "0.0", "0.2", "0.4", "0.6", "0.8", "1.0"])
        ]
    )
    func zeroHasNoSign(shortened: Bool, range: (lowest: Double, highest: Double, expected: [String])) throws {
        let labels = try yLabels(from: CGFloat(range.lowest), to: CGFloat(range.highest), shortened: shortened, height: 1_200)
        #expect(labels == range.expected)
    }

    @Test("Ticks closer than a tenth of K are written in full, so no two labels read the same")
    func fineTicksAreNotShortened() throws {
        // 30 ticks asked for in a tall chart, so none are thinned out and the step is 50.
        let labels = try yLabels(to: 1_500, shortened: true, tickCount: 30, height: 1_200)
        #expect(labels == (0...30).map { String($0 * 50) })
    }

    @Test(
        "Ticks too fine for a suffix use the next smaller one: 50,000 apart is 1050K, not 1M1 twice",
        arguments: [(1_500_000.0, "K"), (1.5e9, "M"), (1.5e12, "B")]
    )
    func fineTicksUseTheNextSmallerSuffix(largest: Double, suffix: String) throws {
        let labels = try yLabels(to: CGFloat(largest), shortened: true, tickCount: 30, height: 1_200)
        #expect(labels == ["0"] + (1...30).map { "\($0 * 50)\(suffix)" })
    }

    @Test("Ticks 0.05 apart are written with two decimals", arguments: [false, true])
    func hundredths(shortened: Bool) throws {
        // 20 ticks asked for in a tall chart, so none are thinned out and the step is 0.05.
        let labels = try yLabels(to: 1, shortened: shortened, tickCount: 20, height: 1_200)
        #expect(labels == (0...20).map { "\($0 / 20)." + String(format: "%02d", $0 % 20 * 5) })
    }

    /// The ticks run from the lowest to the largest multiple of the step within the data. A value that is a multiple, such
    /// as 1.2 with a step of 0.1, can come out a hair short of it in floating point (`1.2 / 0.1` is `11.999999999999998`),
    /// and the tick at the value was then left out, with its label and its grid line: at the top for the largest value, at
    /// the bottom for a lowest value under zero.
    @Test(
        "A value that is a multiple of the step keeps its tick, at the top and at the bottom",
        arguments: [
            (0, 1.2, (0...12).map { "\($0 / 10).\($0 % 10)" }),
            (0, 1.4, (0...7).map { "\($0 * 2 / 10).\($0 * 2 % 10)" }),
            (0, 2.4, (0...12).map { "\($0 * 2 / 10).\($0 * 2 % 10)" }),
            (0, 2.8, (0...14).map { "\($0 * 2 / 10).\($0 * 2 % 10)" }),
            (-1.2, 1, ["-1.2", "-1.0", "-0.8", "-0.6", "-0.4", "-0.2"] + (0...5).map { "\($0 * 2 / 10).\($0 * 2 % 10)" })
        ] as [(Double, Double, [String])]
    )
    func multipleOfTheStepKeepsItsTick(lowest: Double, largest: Double, expected: [String]) throws {
        // Tall enough that none of the ticks are thinned out. A lowest value just under a multiple of the step, -0.3, is
        // in "A tick at zero is never written as minus zero".
        #expect(try yLabels(from: CGFloat(lowest), to: CGFloat(largest), height: 600) == expected)
    }

    @Test("Whole numbers beyond what a Float holds are exact")
    func bigWholeNumbersAreExact() throws {
        // A Float keeps 24 bits: 30,000,000,000 became 30000001024 when the value went through one.
        #expect(try yLabels(to: 100_000_000_000) == ["0"] + (1...10).map { "\($0)" + String(repeating: "0", count: 10) })
    }

    /// An Int holds up to about 9.22 x 10^18 either way; a tick past it written through one would trap. 20 ticks of 0 to
    /// 9.6e18 are 5e17 apart, so the top one, 9.5e18, falls between that and 10^19.
    @Test(
        "Whole numbers just past what an Int holds are written in full",
        arguments: [
            (0, 9.6e18, 20, ["0"] + withZeros((1...19).map { $0 * 5 }, 17)),
            (0, 1e19, 10, ["0"] + withZeros(Array(1...10), 18)),
            (0, 1e20, 10, ["0"] + withZeros(Array(1...10), 19)),
            // Below zero: the data's lowest value, then the domain's 1.
            (-1e19, 1, 10, withZeros((1...10).reversed().map { -$0 }, 18) + ["0"])
        ] as [(Double, Double, CGFloat, [String])]
    )
    func justPastAnInt(lowest: Double, largest: Double, tickCount: CGFloat, expected: [String]) throws {
        let labels = try yLabels(from: CGFloat(lowest), to: CGFloat(largest), tickCount: tickCount, height: 1_200)
        #expect(labels == expected)
    }

    @Test(
        "T goes on past a thousand of them: 1100T, 1200T, not a mix of 900T and 1000000000000000",
        arguments: [(1e15, 10, 100), (1.2e15, 12, 100), (1.2e18, 12, 100_000)]
    )
    func trillionsGoOn(largest: Double, ticks: Int, tStep: Int) throws {
        // Tall enough that none of the thirteen ticks of 1.2e15 and 1.2e18 are thinned out.
        #expect(try yLabels(to: CGFloat(largest), shortened: true, height: 600) == ["0"] + (1...ticks).map { "\($0 * tStep)T" })
    }

    @Test("T stops at 10^26: of the ticks of 0 to 1e26 the nine below are shortened and the tick at 1e26 is written in full")
    func trillionsStopAtTheCutoff() throws {
        // Ticks 1e25 apart: k x 10^13 T for k = 1...9, then 1e26 in full.
        let expected = ["0"] + (1...9).map { "\($0)" + String(repeating: "0", count: 13) + "T" } + ["1" + String(repeating: "0", count: 26)]
        #expect(try yLabels(to: 1e26, shortened: true) == expected)
    }

    @Test("Shortened huge values stay exact: each tick of 0 to 1e24 reads as its own multiple of 100,000,000,000T")
    func shortenedHugeValues() throws {
        // The ticks carry a float error in the last digits (3 x 10^23 comes out a hair low); the tenths of T hide it.
        #expect(try yLabels(to: 1e24, shortened: true) == ["0"] + (1...10).map { "\($0 * 100_000_000_000)T" })
    }

    /// Values too large for an Int are written in full, whole numbers, from the shortest digits that give the value back (a
    /// Double holds 17 at most), then zeros: not the digits of the nearest binary number (10^23 as 99999999999999991611392).
    /// The ticks are worked out as k steps and carry that error: 3 x 10^23 comes out a hair low, and the labels show it.
    @Test(
        "A value too large for an Int is written in full, without a crash or digits that aren't there",
        arguments: [
            // With the shortening off.
            (1e24, false, [
                "0", "100000000000000000000000", "200000000000000000000000", "299999999999999970000000",
                "400000000000000000000000", "500000000000000000000000", "599999999999999950000000",
                "699999999999999900000000", "800000000000000000000000", "900000000000000000000000",
                "1000000000000000000000000"
            ]),
            // With it on, above 10^26, where the tenths of T stop being exact.
            (1e30, true, [
                "0", "100000000000000000000000000000", "200000000000000000000000000000", "300000000000000000000000000000",
                "400000000000000000000000000000", "499999999999999940000000000000", "600000000000000000000000000000",
                "700000000000000000000000000000", "800000000000000000000000000000", "899999999999999900000000000000",
                "999999999999999900000000000000"
            ])
        ]
    )
    func hugeValues(largest: Double, shortened: Bool, expected: [String]) throws {
        #expect(try yLabels(to: CGFloat(largest), shortened: shortened) == expected)
    }
}
