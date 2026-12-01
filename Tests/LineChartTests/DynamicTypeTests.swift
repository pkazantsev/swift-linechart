import Testing
import UIKit
@testable import LineChart

@MainActor
@Suite("Dynamic Type")
struct DynamicTypeTests {
    static let sizes: [UIContentSizeCategory] = [.large, .accessibilityLarge, .accessibilityExtraExtraLarge]
    static let widths: [CGFloat] = [343, 700]
    private let dates = ["12/28", "12/29", "12/30", "12/31", "01/01", "01/02", "01/03"]

    /// A week of data, drawn after checking that the chart and every label really are at `size`.
    private func drawn(size: UIContentSizeCategory, width: CGFloat, height: CGFloat = 240) throws -> ChartHarness {
        let harness = ChartHarness(
            lines: [[0, 100, 400, 200, 600, 300, 500]],
            xLabels: dates,
            width: width,
            height: height,
            contentSize: size
        )
        harness.draw()
        try #require(harness.chart.traitCollection.preferredContentSizeCategory == size)
        try #require(fontSizes(harness) == [ChartHarness.labelFont(at: size).pointSize])
        return harness
    }

    private func fontSizes(_ harness: ChartHarness) -> Set<CGFloat> {
        Set((harness.xLabels + harness.yLabels).map(\.font.pointSize))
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
    }

    @Test("X labels name the columns they sit under", arguments: sizes, widths)
    func xLabelsNameColumns(size: UIContentSizeCategory, width: CGFloat) throws {
        let harness = try drawn(size: size, width: width)
        try requireVisible(harness.xLabels, atLeast: 2)

        try harness.requireXLabelsNameTheirColumns(dates)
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
        // The known defect: the same ticks as at the default size, each centred where it was there.
        let sameTicks = harness.yTexts == atDefaultSize.yTexts
            && zip(harness.yLabels, atDefaultSize.yLabels).allSatisfy { abs($0.frame.midY - $1.frame.midY) < 1 }
        try #require(overlaps == 0 || sameTicks)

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
        try #require(last.frame.maxX <= bounds.maxX || abs(last.frame.midX - harness.x(ofColumn: 6)) <= 1)
        withKnownIssue("The right margin doesn't depend on the X label width") {
            #expect(last.frame.maxX <= bounds.maxX)
        } when: {
            size.isAccessibilityCategory
        }
    }

    @Test("A text size change while the chart is on screen redraws it for that size")
    func textSizeChange() throws {
        let harness = try drawn(size: .large, width: 343)
        let stale = harness.layout
        let fitted = try drawn(size: .accessibilityExtraExtraLarge, width: 343).layout
        try #require(fitted != stale)

        harness.setContentSize(.accessibilityExtraExtraLarge)
        harness.flush()

        try #require(harness.chart.traitCollection.preferredContentSizeCategory == .accessibilityExtraExtraLarge)
        let changed = harness.layout
        // Either nothing changed, which is the known defect, or it is what a chart launched at this size draws.
        try #require(changed == stale || changed == fitted)
        withKnownIssue("The font is resolved once, when the chart is created") {
            #expect(changed == fitted)
        }
    }

    @Test(
        "A chart that changes size redraws itself to fit",
        arguments: [CGSize(width: 700, height: 240), CGSize(width: 343, height: 320)]
    )
    func sizeChange(to size: CGSize) throws {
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
        withKnownIssue("Nothing asks for a redraw when the bounds change") {
            #expect(resized == fitted)
        }
    }
}
