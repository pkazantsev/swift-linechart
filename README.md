# Swift LineChart

![line chart demo](https://s3.amazonaws.com/zeMirco/github/swift-linechart/gif30.gif)

## Usage

Add the package (`https://github.com/pkazantsev/swift-linechart`) in Xcode or in your `Package.swift`, link the `LineChart`
product, and `import LineChart`.

```swift
var lineChart = LineChart()
lineChart.addLine([3, 4, 9, 11, 13, 15])
```

## Features

- Super simple
- Highly customizable
- Auto scaling
- Touch enabled
- Area below lines

## Properties

Both `x` and `y` properties are of type `Coordinate`.
Each can be customized separately and has its own settings for labels, gridlines and axis.

- `labels`: Labels
- `grid`: Grid
- `axis`: Axis

`Labels` can be switched on and off and they can have custom values.

- `visible`: Bool = `true`
- `values`: [String] = `[]`

`Grid` can also be switched on/off, has a custom color and you can specify how many gridlines
you'd like to show.

- `visible`: Bool = `true`
- `count`: CGFloat = `10`
- `color`: UIColor = `UIColor(red: 238/255.0, green: 238/255.0, blue: 238/255.0, alpha: 1) // #eeeeee`

`Axis` can be switched on/off, has a property to its color and you can specify how much the axis
is inset from the border of your UIView.

- `visible`: Bool = `true`
- `color`: UIColor = `UIColor(red: 96/255.0, green: 125/255.0, blue: 139/255.0, alpha: 1) // 607d8b`
- `inset`: CGFloat = `15`

Animations can be customized through the `Animation` settings.

- `enabled`: Bool = `true`
- `duration`: CFTimeInterval = `1`

If you'd like to show extra dots at your data points use the `Dots` features.

- `visible`: Bool = `true`
- `color`: UIColor = `UIColor.whiteColor()`
- `innerRadius`: CGFloat = `8`
- `outerRadius`: CGFloat = `12`
- `innerRadiusHighlighted`: CGFloat = `8`
- `outerRadiusHighlighted`: CGFloat = `12`

In addition to the above mentioned features you can further customize your chart.

- `area`: Bool = `true` - Fill the area between line and x axis
- `lineWidth`: CGFloat = `2` - Set the line width
- `colors`: [UIColor] = `[...]` - Colors for your line charts
- `labelTextStyle`: UIFont.TextStyle = `.caption2` - The text style of the axis labels

#### Dynamic Type

The labels follow the text size the user has chosen, and the chart draws itself again when that changes or
when its size does. It makes room for the labels: the margins grow with the text, the Y axis shows only as many
values as fit above one another (`y.grid.count` is the most it asks for), and when the widest date doesn't fit between two neighbouring columns the chart draws every second, third, ... one (the step is sized for the widest date, whichever dates are drawn). `x.axis.inset` and `y.axis.inset` are the least room the
labels get. The dates start below the lowest Y label, which can hang below the bottom of the plot by at most half its height less
`chartInnerMargin` (the chart keeps room for that), so with an inner margin of 0 the bottom margin is larger than it used to be.
A chart too small for its labels (the room they need would leave less than half of the room for the data that the axis insets give) keeps the axis
insets instead: the labels may overlap or leave the chart, but the data is still drawn the right way round, unless the axis insets and the Y labels
leave no room for it.

Set `labelFont` to use a font of your own instead of `labelTextStyle`. The chart uses it as it is and doesn't
scale it, so set it again when the text size changes.

## Methods

Add line to chart.

  `lineChart.addLine(data: [CGFloat])`

Remove charts, areas and labels but keep axis and grid.

  `lineChart.clear()`

Make whole UIView white again

  `lineChart.clearAll()`

## Delegates

`didSelectDataPoint()`

Touch event happened at or close to data point.

```swift
func didSelectDataPoint(x: CGFloat, yValues: [CGFloat]) {
  println("\(x) and \(yValues)")
}
```

## Examples

#### Single line with default settings.

![line chart demo](https://s3.amazonaws.com/zeMirco/github/swift-linechart/01.png)

```swift
var lineChart = LineChart()
lineChart.addLine([3, 4, 9, 11, 13, 15])
```

#### Two lines without grid and dots.

![two lines without grid and dots](https://s3.amazonaws.com/zeMirco/github/swift-linechart/02.png)

```swift
var lineChart = LineChart()
lineChart.area = false
lineChart.x.grid.visible = false
lineChart.x.labels.visible = false
lineChart.y.grid.visible = false
lineChart.y.labels.visible = false
lineChart.dots.visible = false
lineChart.addLine([3, 4, 9, 11, 13, 15])
lineChart.addLine([5, 4, 3, 6, 6, 7])
```

#### Show x and y axis

![chart with x and y axis](https://s3.amazonaws.com/zeMirco/github/swift-linechart/04.png)

```swift
var lineChart = LineChart()
lineChart.area = false
lineChart.x.grid.count = 5
lineChart.y.grid.count = 5
lineChart.addLine([3, 4, 9, 11, 13, 15])
lineChart.addLine([5, 4, 3, 6, 6, 7])
```


## Tests

The Swift package at the root exists for the tests (Swift Testing). The Xcode project sits next to it, so
point `xcodebuild` at the folder:

```bash
xcodebuild -workspace . -scheme LineChart -destination 'platform=iOS Simulator,name=iPad mini (A17 Pro),OS=26.5' -testLanguage en -testRegion US test
```

A known defect is a test wrapped in `withKnownIssue`: the run passes and reports it. Fixing the defect
makes that test fail until the wrapper is removed. Inputs that crash or hang the process are disabled
tests in `TrapTests.swift`.

`SnapshotTests.swift` compares the chart with images in `Tests/LineChartTests/__Snapshots__`, made on the iOS 26.5 simulator
in US English (`-testLanguage en -testRegion US`); `TEST_RUNNER_RECORD_SNAPSHOTS=1` in front of `xcodebuild` records them again (`xcodebuild` passes only variables with that prefix to the tests).

[TESTING.md](TESTING.md) says how the tests themselves were checked (breakages, correct and wrong fixes) and how to
write a known-issue test that recognises a fix.

## License

MIT
