import Testing
import UIKit
@testable import LineChart

@MainActor
@Suite("Dynamic Type")
struct DynamicTypeTests {
    static let sizes: [UIContentSizeCategory] = [.large, .accessibilityLarge, .accessibilityExtraExtraLarge]
    static let widths: [CGFloat] = [343, 700]

    private func drawn(size: UIContentSizeCategory, width: CGFloat) -> ChartHarness {
        let harness = ChartHarness(
            lines: [[0, 100, 400, 200, 600, 300, 500]],
            xLabels: ["12/28", "12/29", "12/30", "12/31", "01/01", "01/02", "01/03"],
            width: width,
            contentSize: size
        )
        harness.draw()
        return harness
    }

    /// Three Y and two X labels are the fewest the chart should ever thin itself to at these sizes.
    @Test("Both axes keep enough labels to be read", arguments: sizes, widths)
    func enoughLabels(size: UIContentSizeCategory, width: CGFloat) throws {
        let harness = drawn(size: size, width: width)

        try requireVisible(harness.yLabels, atLeast: 3)
        try requireVisible(harness.xLabels, atLeast: 2)
    }

    @Test("X labels don't overlap each other", arguments: sizes, widths)
    func xLabelsDoNotOverlap(size: UIContentSizeCategory, width: CGFloat) throws {
        let harness = drawn(size: size, width: width)
        try requireVisible(harness.xLabels, atLeast: 2)

        #expect(overlappingNeighbours(harness.xLabels) == 0)
    }

    @Test("Y labels don't overlap each other", arguments: sizes, widths)
    func yLabelsDoNotOverlap(size: UIContentSizeCategory, width: CGFloat) throws {
        let harness = drawn(size: size, width: width)
        try requireVisible(harness.yLabels, atLeast: 2)

        withKnownIssue("Every tick is labelled whatever the label height") {
            #expect(overlappingNeighbours(harness.yLabels) == 0)
        } when: {
            size.isAccessibilityCategory
        }
    }

    @Test("X labels get the height their text needs", arguments: sizes, widths)
    func xLabelHeight(size: UIContentSizeCategory, width: CGFloat) throws {
        let harness = drawn(size: size, width: width)
        try requireVisible(harness.xLabels, atLeast: 2)

        withKnownIssue("The label height is the axis inset") {
            #expect(harness.xLabels.allSatisfy { $0.frame.height >= $0.font.lineHeight })
        } when: {
            size.isAccessibilityCategory
        }
    }

    @Test("No label leaves the chart", arguments: sizes, widths)
    func labelsStayInside(size: UIContentSizeCategory, width: CGFloat) throws {
        let harness = drawn(size: size, width: width)
        try requireVisible(harness.xLabels, atLeast: 2)
        try requireVisible(harness.yLabels, atLeast: 2)
        let bounds = harness.chart.bounds
        let all = harness.xLabels + harness.yLabels

        #expect(all.allSatisfy { $0.frame.minX >= 0 && $0.frame.minY >= 0 && $0.frame.maxY <= bounds.maxY })
        #expect(harness.yLabels.allSatisfy { $0.frame.maxX <= bounds.maxX })
        withKnownIssue("The right margin doesn't depend on the X label width") {
            #expect(harness.xLabels.allSatisfy { $0.frame.maxX <= bounds.maxX })
        } when: {
            size.isAccessibilityCategory
        }
    }

    @Test("A text size change while the chart is on screen reaches the labels of both axes")
    func textSizeChange() throws {
        let harness = drawn(size: .large, width: 343)
        let before = ChartHarness.labelFont(at: .large).pointSize
        let after = ChartHarness.labelFont(at: .accessibilityExtraExtraLarge).pointSize
        try #require(after > before)
        try #require((harness.xLabels + harness.yLabels).allSatisfy { $0.font.pointSize == before })

        harness.setContentSize(.accessibilityExtraExtraLarge)
        harness.flush()

        try #require(harness.chart.traitCollection.preferredContentSizeCategory == .accessibilityExtraExtraLarge)
        try requireVisible(harness.xLabels, atLeast: 2)
        try requireVisible(harness.yLabels, atLeast: 2)
        withKnownIssue("The font is resolved once, when the chart is created") {
            #expect((harness.xLabels + harness.yLabels).allSatisfy { $0.font.pointSize == after })
        }
    }

    @Test("A chart that changes size redraws itself to fit")
    func sizeChange() throws {
        let harness = drawn(size: .large, width: 343)
        let endBefore = try #require(vertices(of: harness.lineLayers.first?.path).last?.x)
        try #require(endBefore < 343)

        harness.chart.frame.size.width = 700
        harness.flush()

        try #require(harness.chart.bounds.width == 700)
        try requireVisible(harness.xLabels, atLeast: 2)
        let lineEnd = try #require(vertices(of: harness.lineLayers.first?.path).last?.x)
        let lastLabel = try #require(harness.xLabels.last).frame.midX
        withKnownIssue("Nothing asks for a redraw when the bounds change") {
            #expect(lineEnd > 600)
            #expect(lastLabel > 600)
        }
    }
}
