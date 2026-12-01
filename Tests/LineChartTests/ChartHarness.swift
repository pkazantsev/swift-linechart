import UIKit
@testable import LineChart

/// A chart of a given size, and what it drew.
@MainActor
struct ChartHarness {
    let chart: LineChart
    let delegate = DelegateSpy()

    /// - Parameter xLabels: `nil` gives every column a label like "03"; pass `[]` to leave the chart's
    ///   own default.
    init(lines: [[CGFloat]], xLabels: [String]? = nil, width: CGFloat = 340, height: CGFloat = 240) {
        chart = LineChart(frame: CGRect(x: 0, y: 0, width: width, height: height))
        chart.animation.enabled = false
        chart.area = false
        chart.chartInnerMargin = 8
        chart.y.axis.inset = 24
        chart.delegate = delegate
        lines.forEach { chart.addLine($0) }
        chart.x.labels.values = xLabels ?? (0 ..< (lines.first?.count ?? 0)).map { String(format: "%02d", $0) }
    }

    /// Draws through the layer, as UIKit does on screen.
    func draw() {
        chart.setNeedsDisplay()
        chart.layer.displayIfNeeded()
    }

    private var labels: [UILabel] {
        chart.subviews.compactMap { $0 as? UILabel }
    }

    /// X axis labels, left to right. The chart centres them and right-aligns the Y axis ones.
    var xLabels: [UILabel] {
        labels.filter { $0.textAlignment == .center }.sorted { $0.frame.minX < $1.frame.minX }
    }

    /// Y axis labels, bottom (smallest value) first.
    var yLabels: [UILabel] {
        labels.filter { $0.textAlignment == .right }.sorted { $0.frame.minY > $1.frame.minY }
    }

    var yTexts: [String] {
        yLabels.compactMap(\.text)
    }

    var lineLayers: [CAShapeLayer] {
        (chart.layer.sublayers ?? [])
            .compactMap { $0 as? CAShapeLayer }
            .filter { shape in chart.colors.contains { $0.cgColor == shape.strokeColor } }
    }

    var dots: [DotCALayer] {
        (chart.layer.sublayers ?? []).compactMap { $0 as? DotCALayer }
    }

    /// Where the chart says a column is, learnt the way the app learns it: from the delegate.
    func x(ofColumn column: Int) -> CGFloat {
        chart.selectDataPoint(atIndex: column)
        return delegate.selections.removeLast().x
    }

    func tap(atX x: CGFloat) {
        chart.touchesEnded([StubTouch(at: CGPoint(x: x, y: chart.bounds.midY))], with: UIEvent())
    }

    func drag(toX x: CGFloat) {
        chart.touchesMoved([StubTouch(at: CGPoint(x: x, y: chart.bounds.midY))], with: UIEvent())
    }
}

@MainActor
final class DelegateSpy: LineChartDelegate {
    struct Selection {
        let column: Int
        let x: CGFloat
        let yValues: [CGFloat]
    }

    var selections: [Selection] = []

    nonisolated func didSelectDataPoint(columnIndex index: Int, x: CGFloat, yValues: [CGFloat]) {
        MainActor.assumeIsolated {
            selections.append(Selection(column: index, x: x, yValues: yValues))
        }
    }
}

/// A touch at a fixed point of whichever view asks.
final class StubTouch: UITouch {
    private let point: CGPoint

    init(at point: CGPoint) {
        self.point = point
        super.init()
    }

    override func location(in view: UIView?) -> CGPoint {
        point
    }
}

func overlappingNeighbours(_ labels: [UILabel]) -> Int {
    zip(labels, labels.dropFirst()).filter { $0.frame.intersects($1.frame) }.count
}
