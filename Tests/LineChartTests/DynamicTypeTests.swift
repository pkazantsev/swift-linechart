import Testing
import UIKit
@testable import LineChart

@MainActor
@Suite("Dynamic Type")
struct DynamicTypeTests {
    static let sizes: [UIContentSizeCategory] = [.large, .accessibilityLarge, .accessibilityExtraExtraLarge]
    static let widths: [CGFloat] = [343, 700]

    /// A week of data with the label font the chart would have after launching at `size`.
    private func drawn(size: UIContentSizeCategory, width: CGFloat) -> ChartHarness {
        let harness = ChartHarness(
            lines: [[0, 100, 400, 200, 600, 300, 500]],
            xLabels: ["12/28", "12/29", "12/30", "12/31", "01/01", "01/02", "01/03"],
            width: width
        )
        harness.chart.labelFont = .preferredFont(
            forTextStyle: .caption2,
            compatibleWith: UITraitCollection(preferredContentSizeCategory: size)
        )
        harness.draw()
        return harness
    }

    @Test("Both axes keep enough labels to be read", arguments: sizes, widths)
    func enoughLabels(size: UIContentSizeCategory, width: CGFloat) {
        let harness = drawn(size: size, width: width)

        #expect(harness.yLabels.count >= 3)
        #expect(harness.xLabels.count >= 2)
    }

    @Test("X labels don't overlap each other", arguments: sizes, widths)
    func xLabelsDoNotOverlap(size: UIContentSizeCategory, width: CGFloat) {
        let harness = drawn(size: size, width: width)

        #expect(overlappingNeighbours(harness.xLabels) == 0)
    }

    @Test("Y labels don't overlap each other", arguments: sizes, widths)
    func yLabelsDoNotOverlap(size: UIContentSizeCategory, width: CGFloat) {
        let harness = drawn(size: size, width: width)

        withKnownIssue("Every tick is labelled whatever the label height") {
            #expect(overlappingNeighbours(harness.yLabels) == 0)
        } when: {
            size.isAccessibilityCategory
        }
    }

    @Test("X labels get the height their text needs", arguments: sizes, widths)
    func xLabelHeight(size: UIContentSizeCategory, width: CGFloat) {
        let harness = drawn(size: size, width: width)

        withKnownIssue("The label height is the axis inset") {
            #expect(harness.xLabels.allSatisfy { $0.frame.height >= $0.font.lineHeight })
        } when: {
            size.isAccessibilityCategory
        }
    }

    @Test("No label leaves the chart", arguments: sizes, widths)
    func labelsStayInside(size: UIContentSizeCategory, width: CGFloat) {
        let harness = drawn(size: size, width: width)

        withKnownIssue("The right and top margins don't depend on the label size") {
            #expect((harness.xLabels + harness.yLabels).allSatisfy { harness.chart.bounds.contains($0.frame) })
        } when: {
            size.isAccessibilityCategory
        }
    }

    @Test("A text size change while the chart is on screen reaches its labels")
    func textSizeChange() throws {
        let harness = ChartHarness(lines: [[1, 5, 2]])
        let parent = UIViewController()
        let child = UIViewController()
        let window = UIWindow(frame: harness.chart.frame)
        window.rootViewController = parent
        parent.addChild(child)
        parent.view.addSubview(child.view)
        child.view.addSubview(harness.chart)
        window.isHidden = false
        harness.draw()
        let before = try #require(harness.yLabels.first).font.pointSize

        parent.setOverrideTraitCollection(
            UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraLarge),
            forChild: child
        )
        window.layoutIfNeeded()
        harness.draw()

        try #require(harness.chart.traitCollection.preferredContentSizeCategory == .accessibilityExtraExtraLarge)
        let after = try #require(harness.yLabels.first).font.pointSize
        withKnownIssue("The font is resolved once, when the chart is created") {
            #expect(after > before)
        }
    }
}
