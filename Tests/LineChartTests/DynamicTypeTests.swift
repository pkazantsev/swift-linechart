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
    private func drawn(size: UIContentSizeCategory, width: CGFloat, height: CGFloat = 240) throws -> ChartHarness {
        let harness = ChartHarness(
            lines: [week],
            xLabels: dates,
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
        // The known defect: only the first X label runs into the lowest Y labels.
        try #require(pairs.allSatisfy { $0.x === harness.xLabels.first })

        withKnownIssue("Neither the margins nor the first X label make room for the lowest Y label") {
            #expect(pairs.isEmpty)
        } when: {
            size.isAccessibilityCategory
        }
    }

    @Test("X labels don't overlap each other", arguments: sizes, widths)
    func xLabelsDoNotOverlap(size: UIContentSizeCategory, width: CGFloat) throws {
        let harness = try drawn(size: size, width: width)
        try requireVisible(harness.xLabels, atLeast: 2)

        #expect(overlappingNeighbours(harness.xLabels) == 0)
    }

    @Test("Y labels don't overlap each other", arguments: sizes, widths)
    func yLabelsDoNotOverlap(size: UIContentSizeCategory, width: CGFloat) throws {
        let harness = try drawn(size: size, width: width)
        try requireVisible(harness.yLabels, atLeast: 2)
        let atDefaultSize = try drawn(size: .large, width: width)
        let overlaps = overlappingNeighbours(harness.yLabels)
        // The known defect labels the ticks of the default size, so no other texts appear while it lasts.
        try #require(overlaps == 0 || Set(harness.yTexts).isSubset(of: atDefaultSize.yTexts))

        withKnownIssue("Every tick is labelled whatever the label height") {
            #expect(overlaps == 0)
        } when: {
            size.isAccessibilityCategory
        }
    }

    @Test("X labels get the height their text needs", arguments: sizes, widths)
    func xLabelHeight(size: UIContentSizeCategory, width: CGFloat) throws {
        let harness = try drawn(size: size, width: width)
        try requireVisible(harness.xLabels, atLeast: 2)
        // The known defect: the height stays that of the 24 pt inset.
        try #require(harness.xLabels.allSatisfy { $0.frame.height == 24 || $0.frame.height >= $0.font.lineHeight })

        withKnownIssue("The label height is the axis inset") {
            #expect(harness.xLabels.allSatisfy { $0.frame.height >= $0.font.lineHeight })
        } when: {
            size.isAccessibilityCategory
        }
    }

    @Test("No label leaves the chart", arguments: sizes, widths)
    func labelsStayInside(size: UIContentSizeCategory, width: CGFloat) throws {
        let harness = try drawn(size: size, width: width)
        try requireVisible(harness.xLabels, atLeast: 2)
        try requireVisible(harness.yLabels, atLeast: 2)
        let bounds = harness.chart.bounds
        let all = harness.xLabels + harness.yLabels

        #expect(all.allSatisfy { $0.frame.minX >= 0 && $0.frame.minY >= 0 && $0.frame.maxY <= bounds.maxY })
        #expect(harness.yLabels.allSatisfy { $0.frame.maxX <= bounds.maxX })
        // The known defect: only the last X label overhangs, still centred on the last column.
        let last = try #require(harness.xLabels.last)
        try #require(harness.xLabels.dropLast().allSatisfy { $0.frame.maxX <= bounds.maxX })
        let lastColumn = try harness.x(ofColumn: 6)
        try #require(last.frame.maxX <= bounds.maxX || abs(last.frame.midX - lastColumn) <= 1)
        withKnownIssue("The right margin doesn't depend on the X label width") {
            #expect(last.frame.maxX <= bounds.maxX)
        } when: {
            size.isAccessibilityCategory
        }
    }

    @Test("A text size change while the chart is on screen redraws it for that size")
    func textSizeChange() throws {
        let changes: [(from: UIContentSizeCategory, to: UIContentSizeCategory)] = [
            (.large, .accessibilityExtraExtraLarge),
            (.accessibilityExtraExtraLarge, .large)
        ]
        var redrawn: [Bool] = []
        for (old, new) in changes {
            let harness = try drawn(size: old, width: 343)
            let stale = harness.layout
            let fitted = try drawn(size: new, width: 343).layout
            try #require(fitted != stale)

            harness.setContentSize(new)
            harness.flush()

            try #require(harness.chart.traitCollection.preferredContentSizeCategory == new)
            let changed = harness.layout
            // Either nothing changed, which is the known defect, or it is what a chart launched at this size draws.
            try #require(changed == stale || changed == fitted)
            redrawn.append(changed == fitted)
        }
        // A change that is noticed in one direction only is not a fix.
        try #require(redrawn.allSatisfy { $0 } || redrawn.allSatisfy { !$0 })
        withKnownIssue("The font is resolved once, when the chart is created") {
            #expect(redrawn.allSatisfy { $0 })
        }
    }

    @Test("A chart that changes size redraws itself to fit")
    func sizeChange() throws {
        // Growing in width, in height, and shrinking in both.
        let sizes = [CGSize(width: 700, height: 240), CGSize(width: 343, height: 320), CGSize(width: 300, height: 200)]
        var redrawn: [Bool] = []
        for size in sizes {
            let harness = try drawn(size: .large, width: 343)
            let stale = harness.layout
            let fitted = try drawn(size: .large, width: size.width, height: size.height).layout
            try #require(!fitted.lines.isEmpty && !fitted.xLabels.isEmpty && fitted != stale)

            harness.chart.frame.size = size
            harness.flush()

            try #require(harness.chart.bounds.size == size)
            let resized = harness.layout
            // Either nothing moved, which is the known defect, or it is what a chart of this size draws.
            try #require(resized == stale || resized == fitted)
            redrawn.append(resized == fitted)

            // The app asks for one itself after a change of width.
            harness.draw()

            #expect(harness.layout == fitted)
        }
        // A change that is noticed for some sizes only is not a fix.
        try #require(redrawn.allSatisfy { $0 } || redrawn.allSatisfy { !$0 })
        withKnownIssue("Nothing asks for a redraw when the bounds change") {
            #expect(redrawn.allSatisfy { $0 })
        }
    }
}
