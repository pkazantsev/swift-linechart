


import UIKit
import QuartzCore

// delegate method
public protocol LineChartDelegate: class {
    func didSelectDataPoint(columnIndex index: Int, x: CGFloat, yValues: [CGFloat])
}

/**
 * LineChart
 */
open class LineChart: UIView {
    
    /**
    * Helpers class
    */
    fileprivate class Helpers {

        /**
        * Lighten color.
        */
        fileprivate class func lightenUIColor(_ color: UIColor) -> UIColor {
            var h: CGFloat = 0
            var s: CGFloat = 0
            var b: CGFloat = 0
            var a: CGFloat = 0
            color.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
            return UIColor(hue: h, saturation: s, brightness: b * 1.5, alpha: a)
        }
    }
    
    public struct Labels {
        public var visible: Bool = true
        public var values: [String] = []
        public var textColor: UIColor = .black
    }
    
    public struct Grid {
        public var visible: Bool = true
        public var count: CGFloat = 10
        // #eeeeee
        public var color: UIColor = UIColor(red: 238/255.0, green: 238/255.0, blue: 238/255.0, alpha: 1)
    }
    
    public struct Axis {
        public var visible: Bool = true
        // #607d8b
        public var color: UIColor = UIColor(red: 96/255.0, green: 125/255.0, blue: 139/255.0, alpha: 1)
        public var inset: CGFloat = 15
    }
    
    public struct Coordinate {
        // public
        public var labels: Labels = Labels()
        public var grid: Grid = Grid()
        public var axis: Axis = Axis()
        
        // private
        fileprivate var linear: LinearScale!
        fileprivate var scale: ((CGFloat) -> CGFloat)!
        fileprivate var ticks: (CGFloat, CGFloat, CGFloat)!
    }
    
    public struct Animation {
        public var enabled: Bool = true
        public var duration: CFTimeInterval = 1
    }
    
    public struct Dots {
        public var visible: Bool = true
        public var color: UIColor = .white
        public var innerRadius: CGFloat = 8
        public var outerRadius: CGFloat = 12
        public var innerRadiusHighlighted: CGFloat = 8
        public var outerRadiusHighlighted: CGFloat = 12
    }
    
    public struct HighlightLine {
        public var visible: Bool = true
        public var lineWidth: CGFloat = 0.5
        public var color: UIColor = .gray
    }
    
    // default configuration
    public var area: Bool = true
    public var animation: Animation = Animation()
    public var dots: Dots = Dots()
    public var lineWidth: CGFloat = 2
    public var highlightLine: HighlightLine = HighlightLine()
    /// The text style of the axis labels. The labels follow the text size the user chose, and the chart
    /// draws itself again when that changes.
    public var labelTextStyle: UIFont.TextStyle = .caption2 {
        didSet { setNeedsDisplay() }
    }
    /// A font for the axis labels instead of `labelTextStyle`. The chart uses it as it is and doesn't scale it, so
    /// set it again when the text size changes.
    public var labelFont: UIFont? {
        didSet { setNeedsDisplay() }
    }
    /// Replace big numbers with -k and -m prefixed on Y axis
    public var shortenBigNumsOnYAxis: Bool = false
    /// The locale Y values with decimals are written in, for its decimal separator (`0.5`, `0,5`): the device's.
    var locale: Locale = .autoupdatingCurrent

    public var x: Coordinate = Coordinate()
    public var y: Coordinate = Coordinate()

    /// Used to move lines from chart edges
    public var chartInnerMargin: CGFloat = 0.0
    
    // values calculated on init
    private var drawingHeight: CGFloat = 0 {
        didSet {
            let max = getMaximumValue()
            let min = getMinimumValue()
            y.linear = LinearScale(domain: [min, max], range: [chartInnerMargin, drawingHeight - chartInnerMargin * 2])
            y.scale = y.linear.scale()
            y.ticks = y.linear.ticks(Int(y.grid.count))
        }
    }
    private var drawingWidth: CGFloat = 0 {
        didSet {
            guard let data = dataStore.first else { return }
            x.linear = LinearScale(domain: [0.0, CGFloat(data.count - 1)], range: [chartInnerMargin, drawingWidth - chartInnerMargin * 2])
            x.scale = x.linear.scale()
            x.ticks = x.linear.ticks(Int(x.grid.count))
        }
    }

    public weak var delegate: LineChartDelegate?
    
    // data stores
    private var dataStore: [[CGFloat]] = []
    private var dotsDataStore: [[DotCALayer]] = []
    private var lineLayerStore: [CAShapeLayer] = []

    private var chartMargins: UIEdgeInsets = UIEdgeInsets()
    /// How far below the plot the X labels start, so they clear the lowest Y label (set by `draw`).
    private var xLabelDrop: CGFloat = 0

    private var removeAll: Bool = false
    /// The axis labels the chart added, which the next drawing replaces.
    private var axisLabels: [UILabel] = []
    
    // category10 colors from d3 - https://github.com/mbostock/d3/wiki/Ordinal-Scales
    public var colors: [UIColor] = [
        UIColor(red: 0.121569, green: 0.466667, blue: 0.705882, alpha: 1),
        UIColor(red: 1, green: 0.498039, blue: 0.054902, alpha: 1),
        UIColor(red: 0.172549, green: 0.627451, blue: 0.172549, alpha: 1),
        UIColor(red: 0.839216, green: 0.152941, blue: 0.156863, alpha: 1),
        UIColor(red: 0.580392, green: 0.403922, blue: 0.741176, alpha: 1),
        UIColor(red: 0.54902, green: 0.337255, blue: 0.294118, alpha: 1),
        UIColor(red: 0.890196, green: 0.466667, blue: 0.760784, alpha: 1),
        UIColor(red: 0.498039, green: 0.498039, blue: 0.498039, alpha: 1),
        UIColor(red: 0.737255, green: 0.741176, blue: 0.133333, alpha: 1),
        UIColor(red: 0.0901961, green: 0.745098, blue: 0.811765, alpha: 1)
    ]
    /// Color for chart grid background color, default – nil, no color
    public var chartBackgroundColor: UIColor? = nil
    
    private var highlightShapeLayer: CAShapeLayer!

    /// The font the labels are drawn and measured with, for the text size the chart is shown at.
    private var resolvedLabelFont: UIFont {
        return labelFont ?? .preferredFont(forTextStyle: labelTextStyle, compatibleWith: traitCollection)
    }
    
    override public init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        // A change of size draws the chart again, so its labels and margins fit the new size.
        contentMode = .redraw
    }

    convenience init() {
        self.init(frame: .zero)
    }
    
    required public init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
        contentMode = .redraw
    }

    override open func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.preferredContentSizeCategory != traitCollection.preferredContentSizeCategory {
            setNeedsDisplay()
        }
    }
    
    override open func draw(_ rect: CGRect) {
        
        if removeAll {
            UIGraphicsGetCurrentContext()?.clear(rect)
            return
        }

        // The axis insets are the least room the labels get. Larger text takes what it needs.
        let lineHeight = ceil(resolvedLabelFont.lineHeight)
        // The label of the lowest tick is centred on it, and a tick is at least the inner margin above the bottom of the
        // plot, so the label can hang below the plot by at most half its height less that. The X labels start below that,
        // whether or not the label reaches so far.
        var xLabelDrop = max(0, ceil(lineHeight / 2) - chartInnerMargin)
        var topInset = max(y.axis.inset, ceil(lineHeight / 2) - chartInnerMargin)
        var bottomInset = max(y.axis.inset, lineHeight + xLabelDrop + 4)
        // The first and the last X label are centred on their columns, so half of each hangs out of the plot, to the
        // left and to the right. A few points more keep their text off the edge.
        let xLabelOverhang = x.labels.visible ? ceil(calculateMaxXLabelWidth() / 2) : 0
        let xLabelRoom = xLabelOverhang > 0 ? xLabelOverhang + 4 - chartInnerMargin : 0
        var rightInset = max(x.axis.inset, xLabelRoom)

        // A chart too small for its labels keeps the axis insets, as it did before the labels followed the text size:
        // they may overlap, but the data isn't squeezed to nothing or to a negative size, which would draw it
        // backwards. That is when the room for the labels leaves less than half of the room the axis insets give. The
        // data gets the plot less two inner margins (the scales draw from 0 to the end of their range, and the chart adds
        // the margin once), so that is what is compared.
        if bounds.height - topInset - bottomInset - 2 * chartInnerMargin
            < (bounds.height - 2 * y.axis.inset - 2 * chartInnerMargin) / 2 {
            xLabelDrop = 0
            topInset = y.axis.inset
            bottomInset = y.axis.inset
        }
        self.xLabelDrop = xLabelDrop

        drawingHeight = bounds.height - topInset - bottomInset
        fitYTicksToLabelHeight()

        var maxYLabelSize = calculateMaxYLabelSize()
        maxYLabelSize.width = max(maxYLabelSize.width, x.axis.inset)
        var leftChartMargin = max(maxYLabelSize.width + 8, xLabelRoom)
        if bounds.width - leftChartMargin - rightInset - 2 * chartInnerMargin
            < (bounds.width - maxYLabelSize.width - 8 - x.axis.inset - 2 * chartInnerMargin) / 2 {
            leftChartMargin = maxYLabelSize.width + 8
            rightInset = x.axis.inset
        }

        chartMargins = UIEdgeInsets(top: topInset, left: leftChartMargin, bottom: bottomInset, right: rightInset)

        drawingWidth = bounds.width - chartMargins.left - chartMargins.right
        
        // Remove the labels of the last drawing. Views the chart's owner added stay.
        for label in axisLabels {
            label.removeFromSuperview()
        }
        axisLabels.removeAll()
        
        // remove all lines on device rotation
        for lineLayer in lineLayerStore {
            lineLayer.removeFromSuperlayer()
        }
        lineLayerStore.removeAll()
        
        // remove all dots on device rotation
        for dotsData in dotsDataStore {
            for dot in dotsData {
                dot.removeFromSuperlayer()
            }
        }
        dotsDataStore.removeAll()

        if let bgColor = chartBackgroundColor {
            fillChartBackground(withColor: bgColor)
        }
        
        // draw grid
        if x.grid.visible && y.grid.visible { drawGrid() }
        
        // draw axes
        if x.axis.visible && y.axis.visible { drawAxes() }
        
        // draw labels
        if x.labels.visible { drawXLabels() }
        if y.labels.visible { drawYLabels(maxYLabelSize) }
        
        // draw lines
        for (lineIndex, _) in dataStore.enumerated() {
            
            drawLine(atIndex: lineIndex)
            
            // draw dots
            if dots.visible { drawDataDots(lineIndex) }
            
            // draw area under line chart
            if area { drawAreaBeneathLineChart(atIndex: lineIndex) }
            
        }
        
    }
    
    
    
    /**
     * Get y value for given x value. Or return zero or maximum value.
     */
    private func getYValuesForXValue(_ x: Int) -> [CGFloat] {
        var result: [CGFloat] = []
        for lineData in dataStore {
            if x < 0 {
                result.append(lineData[0])
            } else if x > lineData.count - 1 {
                result.append(lineData[lineData.count - 1])
            } else {
                result.append(lineData[x])
            }
        }
        return result
    }
    
    
    // MARK: - Data points selection
    /**
     * Handle touch events.
     */
    private func handleTouchEvents(_ touches: Set<UITouch>, event: UIEvent?) {
        guard !dataStore.isEmpty, let touch = touches.first else {
            return
        }
        let xValue = touch.location(in: self).x
        drawHighlightLine(xValue)

        selectDataPoint(atIndex: column(atX: xValue))
    }

    /// The column nearest to `xValue`, a position in the chart, or the first or the last one past either end.
    /// Measured from where the columns are drawn, so a touch on a column selects it however many there are, also
    /// in a chart too narrow for its margins, which draws them right to left.
    private func column(atX xValue: CGFloat) -> Int {
        let lastColumn = dataStore[0].count - 1
        guard lastColumn > 0 else { return 0 }
        let first = xPoint(forColumn: 0)
        let step = xPoint(forColumn: 1) - first
        guard step != 0, step.isFinite else { return 0 }
        let nearest = ((xValue - first) / step).rounded()
        return Int(min(max(nearest, 0), CGFloat(lastColumn)))
    }

    /// Selects points for passed column index and calls delegate method, if callDelegate arg is true, 
    ///   as if user tapped on a data point
    public func selectDataPoint(atIndex columnIndex: Int, callDelegate: Bool = true) {
        let yValues: [CGFloat] = getYValuesForXValue(columnIndex)
        highlightDataPoints(columnIndex)
        delegate?.didSelectDataPoint(columnIndex: columnIndex, x: xPoint(forColumn: CGFloat(columnIndex)), yValues: yValues)
    }

    /// Marks previously selected points as not selected
    public func deselectDataPoint(atIndex index: Int) {
        for (lineIndex, dotsData) in dotsDataStore.enumerated() {
            // make all dots white again
            for (columnIndex, dotLayer) in dotsData.enumerated() {
                drawDot(layer: dotLayer, lineIndex: lineIndex, columnIndex: columnIndex)
            }
        }
    }
    
    /**
     * Listen on touch end event.
     */
    override open func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        handleTouchEvents(touches, event: event)
        if let highlightLayer = highlightShapeLayer {
            highlightLayer.removeFromSuperlayer()
        }
    }
    
    
    
    /**
     * Listen on touch move event
     */
    override open func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        handleTouchEvents(touches, event: event)
    }
    
    
    
    /**
     * Highlight data points at index.
     */
    private func highlightDataPoints(_ index: Int) {
        for (lineIndex, dotsData) in dotsDataStore.enumerated() {
            // make all dots white again
            for (columnIndex, dotLayer) in dotsData.enumerated() {
                drawDot(layer: dotLayer, lineIndex: lineIndex, columnIndex: columnIndex)
            }
            // highlight current data point
            let columnIndex: Int
            if index < 0 {
                columnIndex = 0
            } else if index > dotsData.count - 1 {
                columnIndex = dotsData.count - 1
            } else {
                columnIndex = index
            }
            let dotLayer = dotsData[columnIndex]
            drawDot(layer: dotLayer, lineIndex: lineIndex, columnIndex: columnIndex, highlighted: true)
        }
    }
    
    /**
     * Draw higlighLine at left position
     */
    private func drawHighlightLine(_ left: CGFloat) {
        if highlightLine.visible {
            let height = bounds.height
            let width = bounds.width
            var xPosition = left
            
            if left > (width - chartMargins.right) {
                xPosition = width - chartMargins.right
            }

            if left < chartMargins.left + chartInnerMargin {
                xPosition = chartMargins.left + chartInnerMargin
            }

            if let highlightLayer = highlightShapeLayer {
                // Use line already created
                let path = CGMutablePath()

                path.move(to: CGPoint(x: xPosition, y: chartMargins.top))
                path.move(to: CGPoint(x: xPosition, y: height - chartMargins.bottom - chartInnerMargin))
                highlightLayer.path = path
                
                if layer.sublayers?.contains(highlightLayer) == false {
                    layer.addSublayer(highlightLayer)
                }
            } else {
                // Create the line
                let path = CGMutablePath()
                
                path.move(to: CGPoint(x: xPosition, y: chartMargins.top))
                path.move(to: CGPoint(x: xPosition, y: height - chartMargins.bottom - chartInnerMargin))
                
                let highlightLayer = CAShapeLayer()
                highlightLayer.frame = bounds
                highlightLayer.path = path
                highlightLayer.strokeColor = highlightLine.color.cgColor
                highlightLayer.fillColor = nil
                highlightLayer.lineWidth = highlightLine.lineWidth
                
                highlightShapeLayer = highlightLayer
                layer.addSublayer(highlightLayer)
                lineLayerStore.append(highlightLayer)
            }
        }
    }

    // MARK: -
    /**
     * Fill chart background with solid color
     */
    private func fillChartBackground(withColor color: UIColor) {
        color.setFill()

        let chartRect = CGRect(x: chartMargins.left, y: chartMargins.top, width: drawingWidth, height: drawingHeight)
        let path = UIBezierPath(rect: chartRect)
        path.fill()
    }


    /**
     * Draw small dot at every data point.
     */
    private func drawDataDots(_ lineIndex: Int) {
        var dotLayers: [DotCALayer] = []
        
        for index in 0..<dataStore[lineIndex].count {
            
            // draw custom layer with another layer in the center
            let dotLayer = DotCALayer()

            drawDot(layer: dotLayer, lineIndex: lineIndex, columnIndex: index)

            layer.addSublayer(dotLayer)
            dotLayers.append(dotLayer)
            
            // animate opacity
            if animation.enabled {
                let anim = CABasicAnimation(keyPath: "opacity")
                anim.duration = animation.duration
                anim.fromValue = 0
                anim.toValue = 1
                dotLayer.add(anim, forKey: "opacity")
            }
            
        }
        dotsDataStore.append(dotLayers)
    }

    private func drawDot(layer dotLayer: DotCALayer, lineIndex: Int, columnIndex index: Int, highlighted: Bool = false) {
        dotLayer.sublayers?.forEach({ $0.removeFromSuperlayer() })

        let outerRadius = highlighted ? dots.outerRadiusHighlighted : dots.outerRadius

        let xValue = x.scale(CGFloat(index)) + chartMargins.left + chartInnerMargin - outerRadius/2
        let yValue = bounds.height - y.scale(dataStore[lineIndex][index]) - chartMargins.bottom - chartInnerMargin - outerRadius/2

        dotLayer.dotInnerColor = colors[lineIndex]
        dotLayer.innerRadius = highlighted ? dots.innerRadiusHighlighted : dots.innerRadius
        dotLayer.backgroundColor = (highlighted ? Helpers.lightenUIColor(dotLayer.dotInnerColor) : dots.color).cgColor
        dotLayer.cornerRadius = outerRadius / 2
        dotLayer.frame = CGRect(x: xValue, y: yValue, width: outerRadius, height: outerRadius)
    }


    /**
     * Draw x and y axis.
     */
    private func drawAxes() {
        let path = UIBezierPath()
        // draw x-axis
        x.axis.color.setStroke()
        let y0 = bounds.height - y.scale(0) - chartMargins.bottom
        path.move(to: CGPoint(x: chartMargins.left, y: y0))
        path.addLine(to: CGPoint(x: bounds.width - chartMargins.right, y: y0))
        path.stroke()
        // draw y-axis
        y.axis.color.setStroke()
        path.move(to: CGPoint(x: chartMargins.left, y: bounds.height - chartMargins.bottom))
        path.addLine(to: CGPoint(x: chartMargins.left, y: chartMargins.top))
        path.stroke()
    }
    
    
    
    /**
     * Get maximum value in all arrays in data store.
     */
    private func getMaximumValue() -> CGFloat {
        var max: CGFloat = 1
        for data in dataStore {
            let newMax = data.max()!
            if newMax > max {
                max = newMax
            }
        }
        return max
    }
    
    
    
    /**
     * Get maximum value in all arrays in data store.
     */
    private func getMinimumValue() -> CGFloat {
        var min: CGFloat = 0
        for data in dataStore {
            let newMin = data.min()!
            if newMin < min {
                min = newMin
            }
        }
        return min
    }
    
    
    
    /**
     * Draw line.
     */
    private func drawLine(atIndex lineIndex: Int) {
        
        var data = dataStore[lineIndex]
        let path = UIBezierPath()
        
        var xValue = x.scale(0) + chartMargins.left + chartInnerMargin
        var yValue = bounds.height - y.scale(data[0]) - chartMargins.bottom - chartInnerMargin
        path.move(to: CGPoint(x: xValue, y: yValue))
        for index in 1..<data.count {
            xValue = x.scale(CGFloat(index)) + chartMargins.left + chartInnerMargin
            yValue = bounds.height - y.scale(data[index]) - chartMargins.bottom - chartInnerMargin
            path.addLine(to: CGPoint(x: xValue, y: yValue))
        }
        
        let layer = CAShapeLayer()
        layer.frame = bounds
        layer.path = path.cgPath
        layer.strokeColor = colors[lineIndex].cgColor
        layer.fillColor = nil
        layer.lineWidth = lineWidth
        layer.lineCap = CAShapeLayerLineCap.round
        layer.lineJoin = CAShapeLayerLineJoin.round
        self.layer.addSublayer(layer)
        
        // animate line drawing
        if animation.enabled {
            let anim = CABasicAnimation(keyPath: "strokeEnd")
            anim.duration = animation.duration
            anim.fromValue = 0
            anim.toValue = 1
            layer.add(anim, forKey: "strokeEnd")
        }
        
        // add line layer to store
        lineLayerStore.append(layer)
    }
    
    
    
    /**
     * Fill area between line chart and x-axis.
     */
    private func drawAreaBeneathLineChart(atIndex lineIndex: Int) {
        
        var data = dataStore[lineIndex]
        let path = UIBezierPath()
        
        colors[lineIndex].withAlphaComponent(0.2).setFill()
        // move to origin
        path.move(to: CGPoint(x: chartMargins.left + chartInnerMargin, y: bounds.height - y.scale(0) - chartMargins.bottom - chartInnerMargin))
        // add line to first data point
        path.addLine(to: CGPoint(x: chartMargins.left + chartInnerMargin, y: bounds.height - y.scale(data[0]) - chartMargins.bottom - chartInnerMargin))
        // draw whole line chart
        for index in 1..<data.count {
            let x1 = x.scale(CGFloat(index)) + chartMargins.left + chartInnerMargin
            let y1 = bounds.height - y.scale(data[index]) - chartMargins.bottom - chartInnerMargin
            path.addLine(to: CGPoint(x: x1, y: y1))
        }
        // move down to x axis
        path.addLine(to: CGPoint(x: x.scale(CGFloat(data.count - 1)) + chartMargins.left + chartInnerMargin, y: bounds.height - y.scale(0) - chartMargins.bottom - chartInnerMargin))
        // move to origin
        path.addLine(to: CGPoint(x: chartMargins.left + chartInnerMargin, y: bounds.height - y.scale(0) - chartMargins.bottom - chartInnerMargin))
        path.fill()
    }
    
    
    
    /**
     * Draw x grid.
     */
    private func drawXGrid() {
        x.grid.color.setStroke()
        let path = UIBezierPath()
        var x1: CGFloat
        let y1: CGFloat = bounds.height - chartMargins.bottom
        let y2: CGFloat = chartMargins.top
        let (start, stop, step) = x.ticks
        for i in stride(from: start, through: stop, by: step) {
            x1 = xPoint(forColumn: i)
            path.move(to: CGPoint(x: x1, y: y1))
            path.addLine(to: CGPoint(x: x1, y: y2))
        }
        path.stroke()
    }

    /// Returns X position of X axis for passed column index
    private func xPoint(forColumn columnIndex: CGFloat) -> CGFloat {
        return x.scale(columnIndex) + chartMargins.left + chartInnerMargin
    }
    
    /**
     * Draw y grid.
     */
    private func drawYGrid() {
        y.grid.color.setStroke()
        let path = UIBezierPath()
        let x1: CGFloat = chartMargins.left
        let x2: CGFloat = bounds.width - chartMargins.right
        var y1: CGFloat
        let (start, stop, step) = y.ticks
        for i in stride(from: start, through: stop, by: step) {
            y1 = bounds.height - y.scale(i) - chartMargins.bottom - chartInnerMargin
            path.move(to: CGPoint(x: x1, y: y1))
            path.addLine(to: CGPoint(x: x2, y: y1))
        }
        path.stroke()
    }
    
    
    
    /**
     * Draw grid.
     */
    private func drawGrid() {
        drawXGrid()
        drawYGrid()
    }
    
    
    
    /**
     * Draw x labels.
     */
    private func drawXLabels() {
        guard let xAxisData = dataStore.first else { return }
        let font = resolvedLabelFont
        let y = bounds.height - chartMargins.bottom + xLabelDrop

        let printCustomLabel = (x.labels.values.count > 0)

        let labelWidth = calculateMaxXLabelWidth()

        // Every label is as wide as the widest, so when they don't all fit, every second one is drawn, or every third.
        // The step leaves 5 points between the labels: the frames are rounded down to whole points, which can take a
        // point off, and 4 are kept.
        let columnSpacing = xAxisData.count > 1 ? x.scale(1) - x.scale(0) : 0
        let step = columnSpacing > 0
            ? max(1, Int(min(ceil((labelWidth + 5) / columnSpacing), CGFloat(xAxisData.count))))
            : 1

        for index in stride(from: 0, to: xAxisData.count, by: step) {
            let label = UILabel()
            label.font = font
            label.textAlignment = .center
            label.textColor = x.labels.textColor
            label.text = printCustomLabel ? x.labels.values[index] : String(index)

            let xValue = floor(x.scale(CGFloat(index)) + chartMargins.left + chartInnerMargin - labelWidth / 2)
            label.frame = CGRect(x: xValue, y: y, width: labelWidth, height: chartMargins.bottom - xLabelDrop)

            addSubview(label)
            axisLabels.append(label)
        }
    }

    /**
     * Calculates max x label width that will be used for all x labels.
     */
    private func calculateMaxXLabelWidth() -> CGFloat {
        return x.labels.values.reduce(0) { (maxWidth, label) -> CGFloat in
            let current = (label as NSString).boundingRect(with: CGSize.zero, options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: resolvedLabelFont], context: nil)
            if current.size.width > maxWidth {
                return current.size.width
            }
            return maxWidth
        }
    }

    /**
     * Asks for fewer Y ticks until the labels of neighbouring ticks don't touch. Every tick has a label, and
     * the grid follows the ticks.
     */
    private func fitYTicksToLabelHeight() {
        guard y.labels.visible else { return }
        var count = Int(y.grid.count)
        while count > 1 && y.scale(y.ticks.2) - y.scale(0) < resolvedLabelFont.lineHeight {
            count -= 1
            y.ticks = y.linear.ticks(count)
        }
    }

    /**
     * Calculates max y label width that will be used to shift left edge of chart to fit all labels.
     */
    private func calculateMaxYLabelSize() -> CGSize {
        let (start, stop, step) = y.ticks
        return stride(from: start, through: stop, by: step).reduce(.zero) { (maxSize, value) -> CGSize in
            let label = formatYValue(value) as NSString
            let current = label.boundingRect(with: CGSize.zero, options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: resolvedLabelFont], context: nil)
            if current.size.width > maxSize.width {
                return current.size
            }
            return maxSize
        }
    }
    
    /**
     * Draw y labels.
     */
    private func drawYLabels(_ labelSize: CGSize) {
        let (start, stop, step) = y.ticks
        for i in stride(from: start, through: stop, by: step) {
            let yValue = bounds.height - y.scale(i) - chartMargins.bottom - chartInnerMargin - labelSize.height / 2
            // Against the axis, 4 points from it.
            let xValue = chartMargins.left - 4 - labelSize.width
            let label = UILabel(frame: CGRect(x: xValue, y: yValue, width: labelSize.width, height: labelSize.height))
            label.font = resolvedLabelFont
            label.textAlignment = .right
            label.text = formatYValue(i)
            label.textColor = y.labels.textColor
            addSubview(label)
            axisLabels.append(label)
        }
    }

    /**
     * The text of a Y label. With `shortenBigNumsOnYAxis` a value from a thousand up is written with the largest
     * suffix it reaches (K, M, B, T) and at most one decimal, which follows the suffix as in `1K5`, as long as the
     * ticks are at least a tenth of the suffix apart (100 or more for K): finer ones would repeat (`1K1`, `1K1`), so
     * the next smaller suffix is used (`1050M` for ticks 50 million apart), and below K the value is written in full.
     * Values of 10^26 and more are written in full, where the tenths of T stop being exact.
     * Otherwise a value is a whole number, unless the ticks are less than one apart, when it has as many
     * decimals as that step needs, so that neighbouring labels differ.
     */
    private func formatYValue(_ value: CGFloat) -> String {
        // Up to 10^26 the tenths of T are at most 10^15, where the rounding error of the division is well under half a
        // tenth, so every digit is right; above that they would gain digits that aren't there, and the value is written
        // in full.
        if shortenBigNumsOnYAxis, value >= 1_000, value < 1e26 {
            let units: [(CGFloat, String)] = [(1e12, "T"), (1e9, "B"), (1e6, "M"), (1e3, "K")]
            // The largest suffix the value reaches and the ticks are fine enough for; the next smaller one otherwise.
            if let (unit, suffix) = units.first(where: { value >= $0.0 && y.ticks.2 >= $0.0 / 10 }) {
                // Ticks are multiples of their step, so they are whole tenths of the unit.
                let tenths = Int(round(value / unit * 10))
                let decimal = tenths % 10 != 0 ? String(tenths % 10) : ""
                return "\(tenths / 10)\(suffix)\(decimal)"
            }
        }
        let digits = yFractionDigits
        guard digits > 0 else { return wholeNumber(value) }
        // A value that rounds to zero is written as 0, not as -0.0: the first tick can be minus zero, and the tick at zero,
        // worked out as the first tick plus k steps, can miss it by a hair (about -5.6e-17).
        let written = round(value * pow(10, CGFloat(digits))) == 0 ? 0 : value
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = digits
        formatter.maximumFractionDigits = digits
        return formatter.string(from: NSNumber(value: Double(written))) ?? wholeNumber(value)
    }

    /// The value rounded to a whole number. One too large for an `Int` is written from the shortest digits that give
    /// the `Double` back, then zeros (10^23 is `1` and 23 zeros), not from its binary expansion (`9999999999999999161…`).
    /// Above about 10^127 `Decimal` can't hold the value, and the digits of the binary number are written.
    private func wholeNumber(_ value: CGFloat) -> String {
        let rounded = round(value)
        if rounded.isFinite && abs(rounded) >= 9e18 {
            return Decimal(string: "\(Double(rounded))")?.description ?? String(format: "%.0f", Double(rounded))
        }
        return String(Int(rounded))
    }

    /// How many decimals a tick step less than one needs to tell neighbouring ticks apart: 0.5 and 0.2 need
    /// one, 0.05 two.
    private var yFractionDigits: Int {
        let step = y.ticks.2
        guard step.isFinite, step > 0, step < 1 else { return 0 }
        // 15 digits are all a Double has.
        return min(15, Int(ceil(-log10(Double(step)) - 1e-9)))
    }

    /**
     * Add line chart
     */
    public func addLine(_ data: [CGFloat]) {
        dataStore.append(data)
        setNeedsDisplay()
    }
    
    
    
    /**
     * Make whole thing white again.
     */
    public func clearAll() {
        removeAll = true
        clear()
        setNeedsDisplay()
        removeAll = false
    }
    
    
    
    /**
     * Remove charts, areas and labels but keep axis and grid.
     */
    public func clear() {
        // clear data
        dataStore.removeAll()
        setNeedsDisplay()
    }
}



/**
 * DotCALayer
 */
class DotCALayer: CALayer {
    
    var innerRadius: CGFloat = 8
    var dotInnerColor: UIColor = .black
    
    override init() {
        super.init()
    }
    
    override init(layer: Any) {
        super.init(layer: layer)
    }
    
    required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
    }
    
    override func layoutSublayers() {
        super.layoutSublayers()
        let inset = bounds.size.width - innerRadius
        let innerDotLayer = CALayer()
        innerDotLayer.frame = bounds.insetBy(dx: inset/2, dy: inset/2)
        innerDotLayer.backgroundColor = dotInnerColor.cgColor
        innerDotLayer.cornerRadius = innerRadius / 2
        addSublayer(innerDotLayer)
    }
    
}



/**
 * LinearScale
 */
public class LinearScale {
    
    var domain: [CGFloat]
    var range: [CGFloat]
    
    public init(domain: [CGFloat] = [0, 1], range: [CGFloat] = [0, 1]) {
        self.domain = domain
        self.range = range
    }
    
    public func scale() -> (_ x: CGFloat) -> CGFloat {
        return bilinear(domain, range: range, uninterpolate: uninterpolate, interpolate: interpolate)
    }
    
    public func invert() -> (_ x: CGFloat) -> CGFloat {
        return bilinear(range, range: domain, uninterpolate: uninterpolate, interpolate: interpolate)
    }
    
    public func ticks(_ m: Int) -> (CGFloat, CGFloat, CGFloat) {
        return scale_linearTicks(domain, m: m)
    }
    
    private func scale_linearTicks(_ domain: [CGFloat], m: Int) -> (CGFloat, CGFloat, CGFloat) {
        return scale_linearTickRange(domain, m: m)
    }
    
    private func scale_linearTickRange(_ domain: [CGFloat], m: Int) -> (CGFloat, CGFloat, CGFloat) {
        var extent = scaleExtent(domain)
        let span = extent[1] - extent[0]
        var step = CGFloat(pow(10, floor(log(Double(span) / Double(m)) / M_LN10)))
        let err = CGFloat(m) / span * step
        
        // Filter ticks to get closer to the desired count.
        if err <= 0.15 {
            step *= 10
        } else if err <= 0.35 {
            step *= 5
        } else if err <= 0.75 {
            step *= 2
        }
        
        // Round start and stop values to step interval. An end that is a multiple of the step can come out a hair past
        // it in floating point (1.2 / 0.1 is 11.999999999999998), so a quotient that close to a whole number counts as
        // that number and keeps its tick.
        let tolerance: CGFloat = 1e-9
        let start = ceil(extent[0] / step - tolerance) * step
        let stop = floor(extent[1] / step + tolerance) * step + step * 0.5 // inclusive
        
        return (start, stop, step)
    }
    
    private func scaleExtent(_ domain: [CGFloat]) -> [CGFloat] {
        let start = domain[0]
        let stop = domain[domain.count - 1]
        return start < stop ? [start, stop] : [stop, start]
    }
    
    private func interpolate(_ a: CGFloat, b: CGFloat) -> (_ c: CGFloat) -> CGFloat {
        var diff = b - a
        func f(_ c: CGFloat) -> CGFloat {
            return (a + diff) * c
        }
        return f
    }
    
    private func uninterpolate(_ a: CGFloat, b: CGFloat) -> (_ c: CGFloat) -> CGFloat {
        var diff = b - a
        var re = diff != 0 ? 1 / diff : 0
        func f(_ c: CGFloat) -> CGFloat {
            return (c - a) * re
        }
        return f
    }
    
    private func bilinear(_ domain: [CGFloat], range: [CGFloat], uninterpolate: (_ a: CGFloat, _ b: CGFloat) -> (_ c: CGFloat) -> CGFloat, interpolate: (_ a: CGFloat, _ b: CGFloat) -> (_ c: CGFloat) -> CGFloat) -> (_ c: CGFloat) -> CGFloat {
        var u: (_ c: CGFloat) -> CGFloat = uninterpolate(domain[0], domain[1])
        var i: (_ c: CGFloat) -> CGFloat = interpolate(range[0], range[1])
        func f(_ d: CGFloat) -> CGFloat {
            return i(u(d))
        }
        return f
    }
    
}
