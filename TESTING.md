# How the tests are checked

The suite in `Tests/LineChartTests` runs in a few seconds. That tells you it passes, not that it is any good, so the tests were checked as well, by changing the chart and watching what the tests do. This page says what was checked, why, and how to do it again when the tests or the chart change.

## Why not just unit tests

The chart has known defects and will be changed on purpose (the layout for Dynamic Type is done; the fixes for the other defects are still to come). So the tests have three promises to keep:

1. **They pass on the chart as it is**, with each known defect recorded rather than hidden.
2. **They fail when someone breaks the chart.**
3. **They don't fail a correct fix.** A fix of a recorded defect should turn only its own `withKnownIssue` test red ("Known issue was not recorded"), and nothing else.

A green run shows the first. The other two need the chart to change, so they were checked by changing it. Before this was done, 9 of the first 19 plausible wrong fixes passed the suite unnoticed: tests that checked a proxy (the last column's position for the plot's width), took their expectation from the thing under test (a line's columns from its own path) or accepted "nothing changed" for every case when one case had been fixed.

## The checks

Each is run on a copy of the package, on its own, with the whole suite.

| Check | What is changed | The tests must |
| --- | --- | --- |
| **Breakages** | One behaviour of `LineChart.swift` broken at a time (a margin, a sign, a clamp, a removed call): about 85 of them | Fail. Only changes of appearance may survive. |
| **Correct fixes** | A proper fix of each recorded defect and crash, one at a time. Where a defect has more than one reasonable fix (keeping the axes apart, scaling), each of them. The shortened values and small ranges were checked this way until they were fixed (`1K5` or `1.5K`, `0.5` or `0,5`); the tests now fix one way of writing each | Fail only in the wrapper of the defect fixed, with "Known issue was not recorded". A crash fix is applied with its disabled test enabled, and must pass. |
| **Wrong fixes** | Plausible but wrong fixes of each defect, one at a time: hiding the chart instead of clearing it, dropping repeated labels instead of telling them apart, clamping the value passed to the delegate but not the position, fixing one branch of two, redrawing for only some changes, shrinking text to fit, shifting the line away from its dots | Fail for a reason other than the wrapper of the defect they claim to fix. |
| **All fixes together** | Every correct fix, on top of the Dynamic Type layout, with every wrapper removed and every disabled test enabled | Pass in full. The tests name one way of writing shortened values (`1K5`) and small ranges (`0.5`): another way fails them on purpose, so change the tests together with the format. |
| **Repeats and environment** | The suite 15 times in a row (`-test-iterations 15`), and at the smallest and the largest text size with the simulator in dark mode | Pass every time. |

The Dynamic Type layout was checked the same way, by breaking it one change at a time: a label font that ignores the chart's traits, no redraw when the text size changes, none when the chart's size changes, a redraw for every change of traits, no thinning of the Y ticks, no gap between X labels, no room for the last X label, X labels not moved below the lowest Y label, X labels as tall as the axis inset, no room for the first date, Y labels centred in the margin instead of by the axis, only the first date drawn, a step between dates that is too wide, too small for long dates, or none at all, the last date left out, and date frames wider than their text. Each one fails the suite. Two of them show only in a particular test: newer iOS versions (the iOS 26.5 the tests run on among them; where it starts isn't established here) redraw a view whose `draw(_:)` read its traits, so the chart redrawing after a text size change doesn't prove it asks, and few of the tested widths come near the gap between X labels, so a test sweeps the widths.

A fix is written to keep the chart as it was where the defect isn't. For example `LinearScale` ignores where its range starts, and the chart adds the inner margin itself: a fix of the scale alone moves the plot by that margin, which `defaultMargins` rejects on purpose, so the fix has to change the chart's call sites too.

## Writing a known-issue test

The pattern the suite uses, so that a fix is recognised and a different change is not:

* **Wrap only the claim the defect breaks**, in `withKnownIssue`, and check everything else outside it, so the wrapper can't swallow more than the defect.
* **Allow only the two outcomes.** Before the wrapper, `#require` that the result is either what the defect gives today or what a fix gives: `try #require(label == expected || label == defect)`. Anything else is a new failure.
* **A fix must be applied everywhere or not at all.** When several cases must change together (both directions of a text size change, growing and shrinking, each branch that draws the finger line), gather the outcomes and `#require` that all or none are fixed, then wrap "all". Otherwise a fix of one case looks like the defect in the others.
* **Take expectations from a second part of the output, not from the part being judged.** A line's columns are compared with the dots and the delegate's positions, not with the line itself.
* **Don't judge by a bound where a distance is meant.** The plot's width is the distance between the first and the last column, not where the last one is.

## Doing it again

Copy `Package.swift`, `linechart` and `Tests` to a scratch folder, make the change in the copy, and run

```bash
xcodebuild -workspace . -scheme LineChart -destination 'platform=iOS Simulator,name=iPad mini (A17 Pro),OS=26.5' -testLanguage en -testRegion US -skip-testing:LineChartTests/SnapshotTests test
```

for each change on its own, without the snapshot tests (a fix that changes what the chart draws fails them on purpose; see below). In the output, a correct fix shows only `Known issue was not recorded` lines, for the tests of the defect it fixes. A wrong fix shows a failure of another kind (`Expectation failed`, a `#require`), or has to be rejected by a new check. The scripts that drove the runs (a list of fixes, wrong fixes and breakages, applied by text replacement, on three simulators) were throwaway and are not kept here: they match the source's text and break with every edit of it.

The tests expect US English: Y labels use the locale's decimal separator (`0.5`, not `0,5`), so the command pins it. One test sets the chart's own locale to Russian and French to check the comma.

## Snapshots

`SnapshotTests.swift` records what the chart looks like (swift-snapshot-testing 1.19.7, kept by `Package.resolved`), for what the other tests can't see: area fill, grid, axes, background, line width and the colours of lines, dots and labels. The images are in `Tests/LineChartTests/__Snapshots__`:

* the two report charts as the app sets them up (the chart settings, plot background and height the report views use), at the three report widths (343, 565 and 735 points) and three text sizes (large and two accessibility sizes), and a few charts that turn on everything the library can draw, a selected column, a bare chart and custom colours, each in light and in dark mode (a `-dark` suffix): 44 images;
* the Y values and charts too small for their labels, with the Items report's settings at 343 points, in light mode only (neither depends on the appearance): order totals in the millions, shortened (`200K` to `1M`, then `1M2` to `2M2`; `0`, `1M`, `2M` at the largest text size), a range under one with one decimal, the same in Russian with a decimal comma, and at the largest text size a chart 80 points tall and one with dates far wider than itself, which keep the data's height and width while the labels overlap or leave the chart: 7 images, 51 in all;
* **the Dynamic Type layout.** At the two accessibility sizes (24 of the 44 images) the labels are large and the chart makes room for them: no label overlaps another or runs over an edge. Where they don't all fit, the Y axis shows fewer values (0, 200, 400 and 600 instead of every 50; every 100 at accessibility large and 735 points) and the X axis every second or third date: at 343 points 4 of 7 at accessibility large and 3 of 7 at extra extra large, at 565 points all 7 at accessibility large and 4 at extra extra large, at 735 points all 7. The 20 other images (the large size, and the charts that aren't reports) are the same as before the layout change; they use the app's chart settings (inner margin 8, axis inset 24). With the library's own defaults (inner margin 0, inset 15) the layout also changes at the large size: the dates start below the lowest Y label, which can hang below the bottom of the plot, so the bottom margin is larger. Don't re-record to make a test pass: look at what changed first;
* **each image is rendered at its own text size and the regular legibility weight**, passed to the snapshot as traits (the suite passes with the simulator's Bold Text on). The chart reads the text size from the traits it is drawn with, and the snapshot library draws it under traits of its own, so without this an image takes the simulator's text size;
* **dark mode is set up as an app would:** the chart's appearance overridden, the system background behind it and the system label colour for its text. The chart's own colours (lines, grid, axes, dots) are fixed, so where nothing fills the plot (the selected-column image) the grid is nearly white on black and the axes are dim; the report charts keep the white plot the app gives them. The chart bakes a colour into its layers with the *system's* appearance, not its own, so a test that sets a system colour on the chart has to resolve it for the appearance it tests (see `customColours`), or its image depends on the machine's setting;
* compared with `precision: 1`, so every pixel must match, because a grid line or an axis is under one per cent of the pixels (swift-snapshot-testing converts both images to 8-bit sRGB first, so a change only outside sRGB, such as the selected dot's highlight, can pass);
* the next smaller suffix for fine ticks (`1050K`) and values of 10^26 and more are covered by the unit tests only;
* made on the iOS 26.5 simulator in US English. Another runtime draws text slightly differently and fails them.

The suite passes with the simulator in light or in dark mode. A missing image is recorded by a plain run, which fails; `TEST_RUNNER_RECORD_SNAPSHOTS=1` in front of `xcodebuild` records every image again (`xcodebuild` passes only variables with that prefix to the tests; a plain `RECORD_SNAPSHOTS=1` does nothing and the run passes). The selected column's image is stored with a wider colour range than the others, because the highlighted dot's colour is lightened past what sRGB holds, and a viewer that ignores its colour profile shows the whole image muted.

A fix that changes what the chart draws fails the snapshots it changes, on purpose: the correct-fix check above runs without them (`-skip-testing:LineChartTests/SnapshotTests`), and the images are re-recorded in the pull request of the fix, after reading them. The Dynamic Type layout did that to the 24 accessibility images.

The same breakages as above were run against the snapshots: the six that change appearance only (no area fill, no background, no grid, no axes, thicker lines, dots not lightened) are caught by them.

## What this does not cover

* **A text size change on a newer iOS.** UIKit redraws a view whose drawing read a changed trait by itself (seen on iOS 26.5; the version it starts at isn't established here), so a fix that forgets to ask for the redraw still passes the test that the chart draws for the new size, and would only fail on older systems; a separate test calls `traitCollectionDidChange` and checks that it asks. The layout change has to ask for the redraw explicitly.
* **A few wrong fixes still pass.** They are listed in the pull request that added the suite, under Known limitations.
* **iOS 14.5.** Nothing was run there. The tests depend on system font metrics, so they are pinned to one simulator runtime.
