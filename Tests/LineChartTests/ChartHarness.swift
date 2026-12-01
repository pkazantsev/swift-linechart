import Testing
import UIKit
@testable import LineChart

/// A chart on screen at a given size and text size, and what it drew.
@MainActor
struct ChartHarness {
    let chart: LineChart
    let delegate = DelegateSpy()

    private let window: UIWindow
    private let root = UIViewController()
    private let host = UIViewController()

    /// - Parameter xLabels: `nil` gives every column a label like "03"; pass `[]` to leave the chart's
    ///   own default.
    init(
        lines: [[CGFloat]],
        xLabels: [String]? = nil,
        width: CGFloat = 340,
        height: CGFloat = 240,
        contentSize: UIContentSizeCategory = .large
    ) {
        chart = LineChart(frame: CGRect(x: 0, y: 0, width: width, height: height))
        chart.animation.enabled = false
        chart.area = false
        chart.chartInnerMargin = 8
        chart.y.axis.inset = 24
        chart.delegate = delegate
        // The font the chart would have after launching at this text size: it only looks once.
        chart.labelFont = Self.labelFont(at: contentSize)
        for line in lines {
            chart.addLine(line)
        }
        chart.x.labels.values = xLabels ?? (0 ..< (lines.first?.count ?? 0)).map { String(format: "%02d", $0) }

        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 1024, height: 768))
        window.rootViewController = root
        root.addChild(host)
        root.view.addSubview(host.view)
        host.view.addSubview(chart)
        window.isHidden = false
        setContentSize(contentSize)
    }

    static func labelFont(at contentSize: UIContentSizeCategory) -> UIFont {
        .preferredFont(
            forTextStyle: .caption2,
            compatibleWith: UITraitCollection(preferredContentSizeCategory: contentSize)
        )
    }

    /// Changes the text size the chart inherits, as the system setting does, and optionally its width class.
    func setContentSize(_ contentSize: UIContentSizeCategory, widthClass: UIUserInterfaceSizeClass = .regular) {
        let traits = UITraitCollection(traitsFrom: [
            UITraitCollection(preferredContentSizeCategory: contentSize),
            UITraitCollection(horizontalSizeClass: widthClass)
        ])
        root.setOverrideTraitCollection(traits, forChild: host)
        window.layoutIfNeeded()
    }

    /// Asks the chart to draw, and draws it.
    func draw() {
        chart.setNeedsDisplay()
        flush()
    }

    /// Runs pending layout and whatever drawing the chart has asked for itself. Nothing if it hasn't.
    func flush() {
        window.layoutIfNeeded()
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

    /// The dots, left to right and then top to bottom, whatever order their layers are in.
    var dots: [DotCALayer] {
        (chart.layer.sublayers ?? [])
            .compactMap { $0 as? DotCALayer }
            .sorted { ($0.frame.midX, $0.frame.midY) < ($1.frame.midX, $1.frame.midY) }
    }

    /// Where each column's dots are drawn, left to right.
    var dotColumns: [CGFloat] {
        Set(dots.map(\.frame.midX)).sorted()
    }

    /// The line that follows the finger.
    var highlightLine: CAShapeLayer? {
        (chart.layer.sublayers ?? [])
            .compactMap { $0 as? CAShapeLayer }
            .first { $0.strokeColor == chart.highlightLine.color.cgColor }
    }

    /// The layer drawn in a series' colour, wherever it is in the stack.
    func lineLayer(_ series: Int) -> CAShapeLayer? {
        lineLayers.first { $0.strokeColor == chart.colors[series].cgColor }
    }

    /// The line a layer shows, in the chart's coordinates: a starting point joined to each next one by a
    /// straight segment. Empty if the path has any other shape.
    func polyline(of layer: CAShapeLayer?) -> [CGPoint] {
        var points: [CGPoint] = []
        var connected = true
        layer?.path?.applyWithBlock { element in
            guard element.pointee.type == (points.isEmpty ? .moveToPoint : .addLineToPoint) else {
                connected = false
                return
            }
            points.append(element.pointee.points[0])
        }
        return connected ? points.compactMap { layer?.convert($0, to: chart.layer) } : []
    }

    /// Where the chart says a column is, learnt the way the app learns it: from the delegate.
    func x(ofColumn column: Int) throws -> CGFloat {
        chart.selectDataPoint(atIndex: column)
        let selection = delegate.selections.popLast()
        return try #require(selection).x
    }

    /// Fails unless every X label reads as the column it sits under, centred on it. With `endsMayMove`, two
    /// labels may be moved inwards by up to half their width to make room: the first column's to the right,
    /// and to the left the last one, if it reaches the right edge or is still against the last column.
    func requireXLabelsNameTheirColumns(
        _ texts: [String],
        endsMayMove: Bool = true,
        sourceLocation: SourceLocation = #_sourceLocation
    ) throws {
        for (position, label) in xLabels.enumerated() {
            let column = try #require(label.text.flatMap { texts.firstIndex(of: $0) }, sourceLocation: sourceLocation)
            let leeway = label.frame.width / 2 + 1
            let isFirstColumn = position == 0 && column == 0
            let reachesItsColumn = try column == texts.count - 1 && label.frame.maxX >= x(ofColumn: column) - 1
            let isAtRightEdge = position == xLabels.count - 1
                && (reachesItsColumn || label.frame.maxX >= chart.bounds.width - 8)
            let rightwards = endsMayMove && isFirstColumn ? leeway : 1
            let leftwards = endsMayMove && isAtRightEdge ? leeway : 1
            let offset = label.frame.midX - (try x(ofColumn: column))
            try #require(offset >= -leftwards && offset <= rightwards, sourceLocation: sourceLocation)
        }
    }

    /// Fails unless every line plots its values on the scale the Y labels show, which are drawn apart from
    /// the lines, in columns that are evenly spaced and where the dots are, if there are dots.
    func requireLines(toPlot data: [[CGFloat]], sourceLocation: SourceLocation = #_sourceLocation) throws {
        try #require(lineLayers.count == data.count, sourceLocation: sourceLocation)
        try requireVisible(yLabels, atLeast: 2, sourceLocation: sourceLocation)
        let ticks = try yLabels.map { label in
            let value = try #require(label.text.flatMap(Double.init), sourceLocation: sourceLocation)
            return (value: CGFloat(value), y: label.frame.midY)
        }
        let bottom = ticks[0]
        let top = ticks[ticks.count - 1]
        try #require(top.value > bottom.value && bottom.y - top.y > 50, sourceLocation: sourceLocation)
        let pointsPerUnit = (bottom.y - top.y) / (top.value - bottom.value)
        /// Where the scale puts a value.
        func height(of value: CGFloat) -> CGFloat {
            bottom.y - (value - bottom.value) * pointsPerUnit
        }
        for tick in ticks {
            try #require(abs(tick.y - height(of: tick.value)) < 1, sourceLocation: sourceLocation)
        }

        for (series, values) in data.enumerated() {
            let points = polyline(of: lineLayer(series))
            try #require(points.count == values.count && values.count > 1, sourceLocation: sourceLocation)
            let step = (points[values.count - 1].x - points[0].x) / CGFloat(values.count - 1)
            for (column, point) in points.enumerated() {
                let x = points[0].x + CGFloat(column) * step
                let y = height(of: values[column])
                try #require(abs(point.x - x) < 0.5 && abs(point.y - y) < 1, sourceLocation: sourceLocation)
                // The dots mark the columns, so the line has to run through them too.
                try #require(
                    dots.isEmpty || dots.contains { abs($0.frame.midX - point.x) < 0.5 && abs($0.frame.midY - point.y) < 1 },
                    sourceLocation: sourceLocation
                )
            }
        }
    }

    /// Everything the chart shows. Take it before selecting anything: a selection resizes the dots.
    var layout: ChartLayout {
        func described(_ labels: [UILabel]) -> [ChartLayout.Label] {
            labels.map { ChartLayout.Label(text: $0.text, fontSize: $0.font.pointSize, frame: $0.frame) }
        }
        return ChartLayout(
            xLabels: described(xLabels),
            yLabels: described(yLabels),
            lines: chart.colors.indices.compactMap { series in lineLayer(series).map { polyline(of: $0) } },
            dots: dots.map(\.frame)
        )
    }

    func tap(atX x: CGFloat) {
        chart.touchesEnded([StubTouch(at: CGPoint(x: x, y: chart.bounds.midY))], with: UIEvent())
    }

    func drag(toX x: CGFloat) {
        chart.touchesMoved([StubTouch(at: CGPoint(x: x, y: chart.bounds.midY))], with: UIEvent())
    }
}

/// What a chart shows, to compare one that changed with one drawn that way from the start.
struct ChartLayout: Equatable {
    struct Label: Equatable {
        let text: String?
        let fontSize: CGFloat
        let frame: CGRect
    }

    let xLabels: [Label]
    let yLabels: [Label]
    let lines: [[CGPoint]]
    let dots: [CGRect]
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

/// Fails the test if any label is too narrow for its text, which would cut it short.
@MainActor
func requireFullWidth(_ labels: [UILabel], sourceLocation: SourceLocation = #_sourceLocation) throws {
    try #require(
        labels.allSatisfy { $0.frame.width + 1 >= $0.intrinsicContentSize.width },
        sourceLocation: sourceLocation
    )
}

/// Fails the test unless there are at least `count` labels and each has text and somewhere to show it.
@MainActor
func requireVisible(_ labels: [UILabel], atLeast count: Int, sourceLocation: SourceLocation = #_sourceLocation) throws {
    try #require(labels.count >= count, sourceLocation: sourceLocation)
    try #require(
        labels.allSatisfy { !$0.isHidden && !$0.frame.isEmpty && $0.text?.isEmpty == false },
        sourceLocation: sourceLocation
    )
}

@MainActor
func overlappingNeighbours(_ labels: [UILabel]) -> Int {
    zip(labels, labels.dropFirst()).filter { $0.frame.intersects($1.frame) }.count
}
