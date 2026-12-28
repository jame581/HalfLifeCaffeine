# Instinct 2 and 2X Support Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make the app readable and usable on `instinct2` and `instinct2x`, with the current caffeine level in the round window.

**Architecture:** Drawing that differs exists twice, annotated `(:plain)` and `(:window)`; jungle files exclude one per device, so other watches carry none of the new code. Two new `(:window)` modules hold the shared text and frame helpers. Model, storage, delegates and scrolling stay shared.

**Tech Stack:** Monkey C / Connect IQ SDK 9.x, `Toybox.Test` via `pwsh tools/run-tests.ps1`, translation sheets via `pwsh tools/build-translations.ps1`.

**Spec:** `docs/superpowers/specs/2026-12-28-instinct2-support-design.md` (mockup beside it)

## Global Constraints

- Only `instinct2` and `instinct2x`: 176x176, 1 bit, no touch, 64 KB widget memory.
- White on black; the selected row is black on white. No meaning carried by color.
- Limit mark: ` !` from 80 % of the daily limit, ` !!` at or over it, thresholds as in `Util.intakeColor`.
- Content on full screens starts at y 76. Text beside the window: at most 83 px on line 1, 98 px on line 2. Glance text: 88 px on the first status line, 98 px on the second.
- Drawing coordinates are integers. Strings load in `initialize()`. Glance strings and code are marked `glance`.
- Strings come from `translations/*.csv`; never edit generated `strings.xml`.
- The other 94 watches look the same and use no more memory.
- Memory in a release build on `instinct2x`: at least 7 KB free in the drink menu with 3 drinks, at least 4 KB with 24.
- Never run two builds in one output folder at the same time: the compiler crashes.
- "Today" tests can fail between 00:00 and 01:00; rerun later before calling them broken.

## Review Focus

1. **1000 mg or more now** → the number alone, inside the window: `testWindowShowsUnitBelow1000` (Task 2).
2. **Exactly 80 % and exactly 100 % of the limit** → `!` and `!!`, as the colors do: `testLimitMark` (Task 2).
3. **One long word, or text needing three lines** → at most two lines, cut with `…`, no endless loop: `testWrapLongWord`, `testWrapNeverMoreThanTwoLines` (Task 2).
4. **Long user drink name in the bottom row** → time and mg stay whole, the row clears the cut corners: `testRowWidthNarrowsInBottomCorners` (Task 2).
5. **More drinks or days than rows** → the cursor row stays visible and buttons reach every row: `testLogWindowScroll`, `testHistoryWindowScroll` (Task 4).

---

### Task 1: Build split, devices, black-and-white palette

**Files:**
- Create: `resources-window/drawables.xml`, `resources-window/launcher-icon-window.svg`
- Modify: `manifest.xml`, `monkey.jungle`, `test.jungle`, `store.jungle`, `source/Colors.mc`, `source/TimelineView.mc`
- Test: `test/WindowLayoutTest.mc` (new)

**Interfaces:**
- Produces: annotations `(:plain)` (all other watches) and `(:window)` (the two Instincts). In window builds `Colors.BG`, `TRACK` = `0x000000`; every other color = `0xFFFFFF`; `applyTheme()` does nothing.

- [ ] **Step 1:** Commit the Timeline time-limit fix that is already in the working tree, on a new branch `feat/instinct2-support`: `source/CaffeineModel.mc`, `source/TimelineView.mc`, `test/TimelineRangeTest.mc`, message `fix(timeline): no watchdog crash with many recent drinks`. Then commit the spec, mockup and this plan as `docs: Instinct 2 and 2X design and plan`.
- [ ] **Step 2:** Add both products to `manifest.xml`. In each jungle add `window` to `base.excludeAnnotations`, then for both devices repeat that file's own list with `plain` in place of `window`, and extend the resources. For `monkey.jungle`:

```
base.excludeAnnotations = test;demo;window
instinct2.excludeAnnotations = test;demo;plain
instinct2.resourcePath = $(base.resourcePath);resources-window
instinct2x.excludeAnnotations = test;demo;plain
instinct2x.resourcePath = $(base.resourcePath);resources-window
```

- [ ] **Step 3:** Write the failing test:

```monkeyc
(:test, :window)
function testWindowPaletteIsBlackAndWhite(logger) {
    Colors.applyTheme();
    return Colors.BG == 0x000000 && Colors.TRACK == 0x000000
        && Colors.TEXT_DIM == 0xFFFFFF && Colors.TEXT_SECONDARY == 0xFFFFFF
        && Colors.ACCENT == 0xFFFFFF && Colors.WARNING == 0xFFFFFF
        && Colors.DANGER == 0xFFFFFF && Colors.AXIS == 0xFFFFFF;
}
```

- [ ] **Step 4:** Run `pwsh tools/run-tests.ps1 -Device instinct2x`. Expected: only `testWindowPaletteIsBlackAndWhite` fails.
- [ ] **Step 5:** Split the `Colors` values and `applyTheme()` into `(:plain)` and `(:window)` versions. Guard both `setAntiAlias` calls with `dc has :setAntiAlias`.
- [ ] **Step 6:** Draw the icon: 62x62, white caffeine curve and bean on black, no fine detail, same bitmap id `LauncherIcon`.
- [ ] **Step 7:** Run the tests on `instinct2x` and `vivoactive5`: all pass. Build `monkey.jungle` with `-r` for `instinct2x`, `instinct2` and `fenix6`, one output folder each: all succeed, and no launcher-icon scaling warning for the Instincts.
- [ ] **Step 8:** Commit `feat: build for Instinct 2 and 2X with their own palette and icon`.

### Task 2: Text and frame helpers, short titles

**Files:**
- Create: `source/NarrowText.mc`, `source/WindowFrame.mc`
- Modify: `source/RowFit.mc`, `translations/*.csv` (and the generated files)
- Test: `test/WindowLayoutTest.mc`

**Interfaces:**
- Produces, `(:window, :glance) module NarrowText`:
  - `limitMark(intake, limit)` → `""`, `" !"` or `" !!"`
  - `wrap(text, maxFirst, maxSecond, widthOf)` → array of 1 or 2 strings; `widthOf` is a `Method` from String to pixels. Fits on one line → one string. Otherwise breaks at the last space that fits `maxFirst`; what does not fit is cut with `…`.
- Produces, `(:window) module WindowFrame`:
  - constants `CONTENT_TOP = 76`, `ROW_TOP = 86`, `ROW_PITCH = 18`
  - `showsUnit(level)` → Boolean, false when the rounded level is 1000 or more
  - `draw(dc, level, line1, line2)`: clears the screen, draws the number at (144, 25) in `FONT_NUMBER_MILD` with `mg` at (144, 47), or the number alone at (144, 31); then the lines centered at (60, 33) and (56, 52) in `FONT_XTINY`
  - `drawRow(dc, y, text, selected)`: centered row; a selected row gets a white bar from y - 7 to y + 11
  - `rowWidth(y, halfLine)` → pixels: with `bottom = y + halfLine`, 168 while `bottom <= 135`, below that `176 - 2 * (bottom - 135 + 2)`, kept within 0-168
- `RowFit.line(...)` keeps its signature; its width lookup becomes a `(:plain)` / `(:window)` pair, the latter using `WindowFrame.rowWidth`.
- String keys `NarrowCaffeine`, `NarrowTimeline`, `NarrowToday`, `where` = `watch`, `max` = 11.

- [ ] **Step 1:** Write the failing tests, all `(:test, :window)`. The width stub is a class `EightPx` with `function width(s) { return s.length() * 8; }`, passed as `new EightPx().method(:width)`.

| Test | Assertions |
|---|---|
| `testLimitMark` | limit 400: 0 and 319 → `""`; 320 and 399 → `" !"`; 400 and 900 → `" !!"` |
| `testWrapFitsOnOneLine` | `"Clear"`, 88, 98 → `["Clear"]` |
| `testWrapBreaksAtSpace` | `"Tomorrow 06:51"`, 88, 98 → `["Tomorrow", "06:51"]` |
| `testWrapLongWord` | `"Kofeiiniaikajana"`, 88, 98 → one string ending in `…`, at most 88 px |
| `testWrapNeverMoreThanTwoLines` | `"aaaa bbbb cccc dddd eeee ffff"`, 88, 98 → 2 strings, second ends in `…` and is at most 98 px |
| `testWindowShowsUnitBelow1000` | 0.0 and 999.4 → true; 999.6 and 1500.0 → false |
| `testRowWidthNarrowsInBottomCorners` | (86, 9) → 168; (140, 9) → 144; (175, 9) → 74 |
| `testShortTitlesFitBesideWindow` | measured on the `dc` of a 10x10 `Graphics.BufferedBitmap` in `FONT_XTINY`: the three new strings and `TitleHistory` are at most 83 px |

- [ ] **Step 2:** Run on `instinct2x`. Expected: the build fails because `NarrowText` and `WindowFrame` do not exist.
- [ ] **Step 3:** Add the three rows to `translations/en.csv` with the spec's texts, run `pwsh tools/build-translations.ps1 -Sync`, fill in cs, fi, de and fr from the spec's table with the note `draft`, then run it with `-Require fi,cs,de,fr`. Expected: no errors or warnings.
- [ ] **Step 4:** Implement both modules and the `RowFit` pair.
- [ ] **Step 5:** Run the tests on `instinct2x`, then with the simulator language set to each of cs, fi, de and fr for `testShortTitlesFitBesideWindow`. Expected: pass. Run `vivoactive5`: pass.
- [ ] **Step 6:** Commit `feat: text wrapping, limit mark and round-window frame for Instinct 2`.

### Task 3: Main screen and Timeline

**Files:**
- Modify: `source/SummaryView.mc`, `source/TimelineView.mc`
- Test: `test/WindowLayoutTest.mc`

**Interfaces:**
- Consumes: Task 2 modules; `CaffeineModel.getLevels` through `TimelineView.buildCurve`.
- Produces: `(:window) static function TimelineView.visibleLabels(xs, widths)` → array of Booleans. The first, "now" (index 1) and last labels always show; the half-way label (index 2) shows only with at least 3 px to both neighbors.

- [ ] **Step 1:** Write the failing test `testTimelineSkipsCrowdedLabel` `(:test, :window)`: xs `[36, 71, 106, 142]` with widths `[25, 29, 27, 27]` → all true; with widths `[25, 48, 36, 36]` → index 2 false, the rest true.
- [ ] **Step 2:** Run on `instinct2x`. Expected: fails, `visibleLabels` missing.
- [ ] **Step 3:** `SummaryView`: keep the values and the safe-sleep text choice shared; split the drawing.
  - Header `NarrowCaffeine` / `TimelineNow`.
  - Outlined bar at (12, 79), 152x9, filled in proportion to the limit.
  - Safe-sleep line at y 104, or two lines at y 99 and 117 when `wrap` at 168 px returns two.
  - Intake line with limit mark at y 130, or y 138 and 156 after a two-line safe-sleep text or when it wraps itself; use `rowWidth` for its limits.
  - No hint, and its string is not loaded.
- [ ] **Step 4:** `TimelineView`: header `NarrowTimeline` / empty. Graph x 36-142, y 80-136; no area fill, no bottom "Now" line; labels centered at y 148 through `visibleLabels`. Curve, threshold, bedtime, now marker and dots keep their shared code.
- [ ] **Step 5:** Run the tests on `instinct2x` and `vivoactive5`: pass. Screenshot both screens on `instinct2x` with 0 mg, 188 / 400 mg and 1000 / 1000 mg, in 12h and 24h: nothing under the ring or off the corners.
- [ ] **Step 6:** Commit `feat: main screen and timeline for Instinct 2`.

### Task 4: Today's drinks, Day detail, History

**Files:**
- Modify: `source/LogView.mc`, `source/DayDetailView.mc`, `source/HistoryView.mc`, `source/ListArrows.mc`
- Test: `test/NavigationTest.mc`, `test/WindowLayoutTest.mc`

**Interfaces:**
- Consumes: Task 2 modules.
- Produces: in each of the three views, a `(:plain)` / `(:window)` pair of `rowTop(height)`, `rowPitch(height)` and `visibleRows(height)`. Plain returns today's percentages. Window returns 86, 18, 4 for Log and Day detail, and 118, 18, 2 for History (rows start at `rowTop` there).

- [ ] **Step 1:** Mark the tests in `test/NavigationTest.mc` that assert today's row positions (`indexAt`, `arrowAt`, `scrollStart`, `scrollPage` on 100- and 200-pixel screens) `(:test, :plain)`. Do not change their assertions.
- [ ] **Step 2:** Write the failing tests `(:test, :window)`, using that file's existing helpers for lists with n rows, at height 176:
  - `testLogWindowScroll`: 9 drinks; `scrollStart` is 0 for cursor 0-3, 1 for cursor 4, 5 for cursor 8.
  - `testHistoryWindowScroll`: 20 days; for every cursor from 0 to 19 reached by `moveSelection(1)`, `scrollStart <= cursor < scrollStart + 2`. Make History's `scrollStart(height)` public, as in `LogView`.
  - `testDayDetailWindowPaging`: 9 drinks; `scrollPage(1, 176)` gives `firstRow` 4, then 5, then stays at 5.
- [ ] **Step 3:** Run on `instinct2x`. Expected: these three fail on row counts.
- [ ] **Step 4:** Add the layout pairs and use them in drawing, `indexAt`, `arrowAt` and scrolling.
- [ ] **Step 5:** Split the drawing for window builds. ▲ at (56, 68) on all three, so titles stay while scrolled.
  - Log: header `NarrowToday` / day total with mark; rows through `drawRow`; ▼ at (88, 162).
  - Day detail: header short date (`DateShort`) / day total with mark; rows through `drawRow`, none selected; ▼ at (88, 162). Load `DateShort` instead of `DateLong`.
  - History: header `TitleHistory` / empty; 14 bars, 10 px slots from x 18, 7 px wide, y 76-114; dashed limit line, black where it crosses a bar; date from x 24, mg with mark up to x 152; ▼ at (88, 164).
  - Empty and expired messages: `wrap` at 160 px, centered around y 110.
- [ ] **Step 6:** Run the tests on `instinct2x` and `vivoactive5`: pass. Screenshot each list empty, with 3 and with 9 entries, cursor on the last row, and a 30-letter drink name in row 4.
- [ ] **Step 7:** Commit `feat: drink lists and history for Instinct 2`.

### Task 5: Glance

**Files:**
- Modify: `source/GlanceView.mc`
- Test: `test/WindowLayoutTest.mc`

**Interfaces:**
- Consumes: `NarrowText.limitMark`, `NarrowText.wrap`.

- [ ] **Step 1:** Write the test `testGlanceStatusFits` `(:test, :window)`: with the real `FONT_XTINY` widths, wrap `GlanceSafeAt`, `GlanceSafeTomorrow` filled with `10:07` + space + `TimePM`, `GlanceSafeIn` filled with `23h 59m` in the language's units, and `Clear`, at 88 and 98 px. No line may end in `…`. This guards the translations, so it may pass at once.
- [ ] **Step 2:** Run it on `instinct2x` in all five languages. If one fails, shorten that sheet's text and list it for its translator.
- [ ] **Step 3:** Split the drawing: number and `mg` at y 10 starting at x 6, limit mark after `mg` only if it ends by x 88; outlined bar at (0, 22), 86x4; status lines at y 35 and 52. Nothing is drawn right of x 98.
- [ ] **Step 4:** Run the tests on `instinct2x` and `fenix6`: pass. Screenshot the glance for 0 mg, a safe time tomorrow and 1500 mg, in all five languages.
- [ ] **Step 5:** Commit `feat: glance for Instinct 2`.

### Task 6: Screen walk, memory, docs, test build

**Files:**
- Modify: `tools/sim-matrix.ps1`, `README.md`, `CLAUDE.md`, `docs/store-listing.md` and its cs, de, fi and fr versions

- [ ] **Step 1:** Teach `Test-HistoryShown` about 1-bit screens (`bitsPerPixel` 1 in `compiler.json`): History shows when the rows y 122 and 136 of the display are mostly white and y 117 and 148 mostly black. No Log cursor row gives that pattern.
- [ ] **Step 2:** Run `pwsh tools/sim-matrix.ps1 -Devices instinct2x,instinct2 -Langs en,de,fr,fi,cs -Seed`, one device per run to keep runs short. It takes over the mouse, so ask Jan first. Expected: every sheet complete, no text cut by the ring or corners.
- [ ] **Step 3:** Run it for `fenix6` and `vivoactive5` in English and compare with the same run on `main`: screens look unchanged.
- [ ] **Step 4:** Measure free memory with a temporary, uncommitted `System.getSystemStats()` print in release builds: `instinct2x` drink menu with 3 and 24 drinks meets the Global Constraints; `fenix6` free memory is no lower than on `main`.
- [ ] **Step 5:** Run the full suite on `instinct2x`, `instinct2`, `fenix6` and `vivoactive5`: all pass. Build the `.iq` for all 96 watches: succeeds.
- [ ] **Step 6:** Docs: 96 watches and the Instinct 2 and 2X in the device lists. In `CLAUDE.md`, add the `(:plain)` / `(:window)` rule, `resources-window/`, the missing `setAntiAlias`, and that unit tests run without the watchdog.
- [ ] **Step 7:** Build a release `.prg` for `instinct2x` to `bin/` for Brian. Jan sends it.
- [ ] **Step 8:** Commit `docs: Instinct 2 and 2X support`. Push, merge, version and store upload are Jan's call.
