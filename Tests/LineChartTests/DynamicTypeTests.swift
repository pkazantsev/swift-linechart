import Testing
import UIKit
@testable import LineChart

@MainActor
@Suite("Dynamic Type")
struct DynamicTypeTests {
    static let sizes: [UIContentSizeCategory] = [.large, .accessibilityLarge, .accessibilityExtraExtraLarge]
    static let widths: [CGFloat] = [343, 700]
    private let week: [CGFloat] = [0, 100, 400, 200, 600, 300, 500]
    private let dates = ["12/28", "12/29", "12/30", "12/31", "01/01", "01/02", "01/03"]

    /// A week of data, drawn after checking that the chart and every label really are at `size`.
    private func drawn(
        size: UIContentSizeCategory,
        width: CGFloat,
        height: CGFloat = 240,
        lines: [[CGFloat]]? = nil,
        dates: [String]? = nil
    ) throws -> ChartHarness {
        let harness = ChartHarness(
            lines: lines ?? [week],
            xLabels: dates ?? self.dates,
            width: width,
            height: height,
            contentSize: size
        )
        harness.draw()
        try #require(harness.chart.traitCollection.preferredContentSizeCategory == size)
        let fontSizes = Set((harness.xLabels + harness.yLabels).map(\.font.pointSize))
        try #require(fontSizes == [ChartHarness.labelFont(at: size).pointSize])
        return harness
    }

    /// Three Y and two X labels are the fewest the chart should ever thin itself to at these sizes.
    @Test("Both axes keep enough labels to be read", arguments: sizes, widths)
    func enoughLabels(size: UIContentSizeCategory, width: CGFloat) throws {
        let harness = try drawn(size: size, width: width)

        try requireVisible(harness.yLabels, atLeast: 3)
        try requireVisible(harness.xLabels, atLeast: 2)
    }

    @Test("Labels are wide enough for their text, and Y labels tall enough", arguments: sizes, widths)
    func wholeLabels(size: UIContentSizeCategory, width: CGFloat) throws {
        let harness = try drawn(size: size, width: width)
        try requireVisible(harness.xLabels, atLeast: 2)
        try requireVisible(harness.yLabels, atLeast: 2)

        try requireFullWidth(harness.xLabels + harness.yLabels)
        #expect(harness.yLabels.allSatisfy { $0.frame.height + 1 >= $0.font.lineHeight })
        // Shrinking the text to fit would undo the text size.
        #expect((harness.xLabels + harness.yLabels).allSatisfy { !$0.adjustsFontSizeToFitWidth })
    }

    @Test("X labels name the columns they sit under", arguments: sizes, widths)
    func xLabelsNameColumns(size: UIContentSizeCategory, width: CGFloat) throws {
        let harness = try drawn(size: size, width: width)
        try requireVisible(harness.xLabels, atLeast: 2)

        try harness.requireXLabelsNameTheirColumns(dates)
    }

    @Test("The data stays on the labelled scale, with the labels outside it", arguments: sizes, widths)
    func labelsFrameThePlot(size: UIContentSizeCategory, width: CGFloat) throws {
        let harness = try drawn(size: size, width: width)
        try requireVisible(harness.xLabels, atLeast: 2)

        try harness.requireLines(toPlot: [week])
        let points = harness.polyline(of: harness.lineLayer(0))
        let firstColumn = try #require(points.first?.x)
        // The week starts at 0, the lowest value.
        let lowest = try #require(points.first?.y)
        let lastColumn = try #require(points.last?.x)

        // The labels take their room from the plot, not most of it.
        #expect(lastColumn - firstColumn > harness.chart.bounds.width * 0.5)
        #expect(harness.yLabels.allSatisfy { $0.frame.maxX <= firstColumn })
        #expect(harness.xLabels.allSatisfy { $0.frame.minY >= lowest })
    }

    @Test("X and Y labels don't overlap each other", arguments: sizes, widths)
    func axesDoNotOverlap(size: UIContentSizeCategory, width: CGFloat) throws {
        let harness = try drawn(size: size, width: width)
        try requireVisible(harness.xLabels, atLeast: 2)
        try requireVisible(harness.yLabels, atLeast: 2)
        let pairs = harness.xLabels.flatMap { x in
            harness.yLabels.filter { $0.frame.intersects(x.frame) }.map { (x: x, y: $0) }
        }

        #expect(pairs.isEmpty)
    }

    @Test("X labels don't overlap each other", arguments: sizes, widths)
    func xLabelsDoNotOverlap(size: UIContentSizeCategory, width: CGFloat) throws {
        let harness = try drawn(size: size, width: width)
        try requireVisible(harness.xLabels, atLeast: 2)

        #expect(overlappingNeighbours(harness.xLabels) == 0)
    }

    /// Dates that touch read as one, and at a few widths they would only just not overlap.
    @Test("X labels keep a gap between them at every width", arguments: sizes)
    func xLabelsKeepAGap(size: UIContentSizeCategory) throws {
        for width in stride(from: 250 as CGFloat, through: 800, by: 3) {
            let harness = try drawn(size: size, width: width)
            try requireVisible(harness.xLabels, atLeast: 2)
            let gaps = zip(harness.xLabels, harness.xLabels.dropFirst()).map { $1.frame.minX - $0.frame.maxX }

            #expect(gaps.allSatisfy { $0 >= 4 }, "at \(width) points")
        }
    }

    @Test("Y labels don't overlap each other", arguments: sizes, widths)
    func yLabelsDoNotOverlap(size: UIContentSizeCategory, width: CGFloat) throws {
        let harness = try drawn(size: size, width: width)
        try requireVisible(harness.yLabels, atLeast: 2)

        #expect(overlappingNeighbours(harness.yLabels) == 0)
    }

    @Test("X labels get the height their text needs", arguments: sizes, widths)
    func xLabelHeight(size: UIContentSizeCategory, width: CGFloat) throws {
        let harness = try drawn(size: size, width: width)
        try requireVisible(harness.xLabels, atLeast: 2)

        #expect(harness.xLabels.allSatisfy { $0.frame.height >= $0.font.lineHeight })
    }

    @Test("No label leaves the chart", arguments: sizes, widths)
    func labelsStayInside(size: UIContentSizeCategory, width: CGFloat) throws {
        let harness = try drawn(size: size, width: width)
        try requireVisible(harness.xLabels, atLeast: 2)
        try requireVisible(harness.yLabels, atLeast: 2)
        let bounds = harness.chart.bounds
        let all = harness.xLabels + harness.yLabels

        #expect(all.allSatisfy { $0.frame.minX >= 0 && $0.frame.minY >= 0 && $0.frame.maxY <= bounds.maxY })
        #expect(all.allSatisfy { $0.frame.maxX <= bounds.maxX })
    }

    /// The margins come from the labels, so a chart whose Y labels are narrow, or whose dates are long, still has room
    /// for the first and the last date.
    @Test("No label leaves the chart, whatever the values and the dates", arguments: sizes, widths)
    func labelsStayInsideForOtherData(size: UIContentSizeCategory, width: CGFloat) throws {
        let longDates = ["December 28", "December 29", "December 30", "December 31", "January 1", "January 2", "January 3"]
        let cases: [(lines: [[CGFloat]], dates: [String])] = [
            ([[0, 1, 2, 3, 4, 5, 6]], dates),
            ([week], longDates)
        ]
        for (lines, dates) in cases {
            let harness = try drawn(size: size, width: width, lines: lines, dates: dates)
            try requireVisible(harness.xLabels, atLeast: 1)
            try requireVisible(harness.yLabels, atLeast: 2)
            // The step below is judged by the width of the dates, so they must have all of it.
            try requireFullWidth(harness.xLabels + harness.yLabels)
            let bounds = harness.chart.bounds
            let all = harness.xLabels + harness.yLabels

            #expect(all.allSatisfy { $0.frame.minX >= 0 && $0.frame.maxX <= bounds.maxX })
            #expect(all.allSatisfy { $0.frame.minY >= 0 && $0.frame.maxY <= bounds.maxY })
            // The dates drawn are the first and every k-th after it, to within one step of the last: leaving the
            // last one out where it fits would otherwise go unnoticed.
            let columns = try harness.xLabels.map { label in
                try #require(label.text.flatMap { dates.firstIndex(of: $0) })
            }
            #expect(columns.first == 0)
            // The step between the dates drawn; with one date only, one that would leave all the others out.
            let step = columns.count > 1 ? columns[1] - columns[0] : dates.count
            if columns.count > 1 {
                #expect(zip(columns, columns.dropFirst()).allSatisfy { $1 - $0 == step })
                #expect(columns[columns.count - 1] + step > dates.count - 1)
            }
            // Not too close: the dates drawn keep their 4 points.
            let gaps = zip(harness.xLabels, harness.xLabels.dropFirst()).map { $1.frame.minX - $0.frame.maxX }
            #expect(gaps.allSatisfy { $0 >= 4 })
            // Not too few: a step one smaller would have put the dates less than 5 points apart, so it didn't fit.
            // Judged by the width of the text, not by the frames the chart gave it (a point is allowed for how it measures).
            let columnSpacing = try harness.x(ofColumn: 1) - harness.x(ofColumn: 0)
            let font = try #require(harness.xLabels.first?.font)
            let textWidth = dates.map { ($0 as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
            #expect(step == 1 || CGFloat(step - 1) * columnSpacing - textWidth < 5 + 1)
            // The margin can be wider than the Y labels, which stay by the axis, 4 points from it.
            let axis = try harness.x(ofColumn: 0) - harness.chart.chartInnerMargin
            #expect(harness.yLabels.allSatisfy { axis - $0.frame.maxX >= 3 && axis - $0.frame.maxX <= 5 })
        }
    }

    @Test("A text size change while the chart is on screen redraws it for that size")
    func textSizeChange() throws {
        let changes: [(from: UIContentSizeCategory, to: UIContentSizeCategory)] = [
            (.large, .accessibilityExtraExtraLarge),
            (.accessibilityExtraExtraLarge, .large)
        ]
        for (old, new) in changes {
            let harness = try drawn(size: old, width: 343)
            let stale = harness.layout
            let fitted = try drawn(size: new, width: 343).layout
            try #require(fitted != stale)

            harness.setContentSize(new)
            harness.flush()

            try #require(harness.chart.traitCollection.preferredContentSizeCategory == new)
            // What a chart launched at the new size draws, in both directions.
            #expect(harness.layout == fitted)
        }
    }

    /// Newer iOS versions (iOS 26.5, which the tests run on, does) invalidate a view whose `draw(_:)` read its traits, so
    /// the chart redrawing after a text size change doesn't show that it asks. Older systems only redraw when asked.
    @Test("A change of text size asks the chart to draw again, and another change of traits doesn't")
    func textSizeChangeAsksForRedraw() throws {
        let harness = try drawn(size: .large, width: 343)
        harness.chart.layer.displayIfNeeded()
        try #require(!harness.chart.layer.needsDisplay())

        // The traits before the change: the same text size, another width class.
        let otherWidthClass = UITraitCollection(traitsFrom: [
            harness.chart.traitCollection,
            UITraitCollection(horizontalSizeClass: .compact)
        ])
        harness.chart.traitCollectionDidChange(otherWidthClass)
        #expect(!harness.chart.layer.needsDisplay())

        // The traits before the change: another text size.
        harness.chart.traitCollectionDidChange(UITraitCollection(preferredContentSizeCategory: .accessibilityLarge))
        #expect(harness.chart.layer.needsDisplay())
    }

    @Test("A chart that changes size redraws itself to fit")
    func sizeChange() throws {
        // Growing in width, in height, and shrinking in both.
        let sizes = [CGSize(width: 700, height: 240), CGSize(width: 343, height: 320), CGSize(width: 300, height: 200)]
        for size in sizes {
            let harness = try drawn(size: .large, width: 343)
            let stale = harness.layout
            let fitted = try drawn(size: .large, width: size.width, height: size.height).layout
            try #require(!fitted.lines.isEmpty && !fitted.xLabels.isEmpty && fitted != stale)

            harness.chart.frame.size = size
            harness.flush()

            try #require(harness.chart.bounds.size == size)
            // What a chart of this size draws, with nobody asking for it.
            #expect(harness.layout == fitted)
        }
    }

    /// A chart with no room for its labels may overlap them, but it must still plot its values the right way up
    /// and left to right: margins that left a negative plot drew the data backwards.
    @Test("A chart too small for its labels still plots its data the right way round")
    func tooSmallForTheLabels() throws {
        let tooTall = try drawn(size: .accessibilityExtraExtraLarge, width: 343, height: 80, lines: [[0, 100, 50]])
        let heights = tooTall.polyline(of: tooTall.lineLayer(0)).map(\.y)
        try #require(heights.count == 3)
        // 100 is above 50, which is above 0 (a smaller y is higher).
        #expect(heights[1] < heights[2] && heights[2] < heights[0])
        #expect(heights.allSatisfy { $0 >= 0 && $0 <= 80 })

        let longDate = String(repeating: "Wednesday ", count: 6)
        let tooWide = try drawn(
            size: .accessibilityExtraExtraLarge,
            width: 343,
            lines: [[0, 100, 50]],
            dates: [longDate, longDate, longDate]
        )
        let columns = tooWide.polyline(of: tooWide.lineLayer(0)).map(\.x)
        try #require(columns.count == 3)
        #expect(columns[0] < columns[1] && columns[1] < columns[2])
        #expect(columns.allSatisfy { $0 >= 0 && $0 <= 343 })
    }

    /// The data gets the plot less two inner margins (the scales draw from 0 to the end of their range, and the
    /// chart adds the margin once). A chart whose room for the labels still leaves the data more than half of what the
    /// axis insets would give must keep that room: counting three margins dropped it to the axis insets too early.
    @Test("A chart whose labels leave the data more than half its room keeps the room for the labels")
    func labelsKeepTheirRoomWhileTheDataHasMore() throws {
        let harness = ChartHarness(lines: [[0, 100]], xLabels: ["12/28", "12/29"], width: 343, height: 100, contentSize: .accessibilityLarge)
        harness.chart.chartInnerMargin = 8
        harness.chart.x.axis.inset = 24
        harness.chart.y.axis.inset = 24
        harness.draw()
        let lineHeight = ceil(ChartHarness.labelFont(at: .accessibilityLarge).lineHeight)
        // The room for the labels: 24 above, the date line, its drop and 4 points below. The insets alone give 24 and 24.
        let drop = ceil(lineHeight / 2) - 8
        let bottom = lineHeight + drop + 4
        try #require(bottom > 24 && 100 - 24 - bottom - 16 > 0)
        // Half of what the axis insets give: (100 - 48 - 16) / 2 = 18. The labels leave 100 - 24 - bottom - 16.
        try #require(100 - 24 - bottom - 16 >= 18 && 100 - 24 - bottom - 24 < 18)
        let heights = harness.polyline(of: harness.lineLayer(0)).map(\.y)
        try #require(heights.count == 2)
        #expect(heights[0] - heights[1] == 100 - 24 - bottom - 16)
    }

    /// The scales draw the data in the plot less two inner margins, so a plot that is just bigger than that
    /// still has almost no room for the data: the line was flat, or the columns ran backwards.
    @Test("A chart whose plot is just above two inner margins still plots its data the right way round")
    func plotJustAboveTheInnerMargins() throws {
        let tall = ChartHarness(lines: [[0, 100, 50]], width: 343, height: 80, contentSize: .accessibilityLarge)
        tall.draw()
        let heights = tall.polyline(of: tall.lineLayer(0)).map(\.y)
        try #require(heights.count == 3)
        // Before the fix all three points were drawn at the same height.
        #expect(heights[1] < heights[2] && heights[2] < heights[0])

        let narrow = ChartHarness(lines: [[0, 100, 50]], xLabels: ["12/28", "12/29", "12/30"], width: 88, height: 240, contentSize: .accessibilityLarge)
        narrow.chart.x.axis.inset = 15
        narrow.chart.y.axis.inset = 15
        narrow.draw()
        let columns = narrow.polyline(of: narrow.lineLayer(0)).map(\.x)
        try #require(columns.count == 3)
        #expect(columns[0] < columns[1] && columns[1] < columns[2])
    }
}
