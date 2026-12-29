# Instinct 2 and Instinct 2X support

Date: 2026-12-28
Status: approved 2026-12-29, released in v1.7.0 (2026-12-29). Measured against the
memory goal below: `instinct2x` 6.9 KB free with 3 drinks and 3.4 KB with 24
(goal 7 and 4), `fenix6` about 1 KB less than v1.6.1 (goal: no growth). Both were
accepted in exchange for the crash fixes in the same release.

## Why

A store user asked for Instinct 2X support. The app already compiles for it, but
the Timeline crashes, the round window hides part of every screen, and
everything that relies on color or dim gray is lost on the black-and-white
display. The Instinct 2 has the same screen and window, so both come together.

## Goals

1. `instinct2` and `instinct2x` in `manifest.xml` (96 watches), every screen
   readable and usable with buttons only.
2. The current caffeine level sits in the round window on every full screen.
3. Nothing depends on color.
4. The other 94 watches keep their layout, and their memory use does not grow.

## Non-goals

- Instinct 2S (163x156), Instinct E, Instinct 3 Solar and Instinct Crossover:
  other sizes, windows or none, and not tested.
- New features, or changes to the decay math, storage or phone sync.
- The theme setting: it has no effect on a 1-bit screen, which is always black.

## Anti-goals

- Shipping text that is cut off by the window in any of the five languages.
- Running out of memory with a realistic number of drinks.

## What the watch gives us

Measured in the simulator on `instinct2x`; `instinct2` has the same geometry.

| Fact | Value |
|---|---|
| Screen | 176x176, semi-octagon, 1 bit (black/white), no touch |
| Round window (`WatchUi.getSubscreen()`) | x 113-175, y 0-62, drawn with the normal `dc` |
| Bezel ring around it | hides about x > 100 at the window's middle, down to y 75 |
| Cut corners | top left below x + y = 41; bottom corners from y 135 down |
| Text beside the window | 83 px on the first line, about 98 px on the second |
| `FONT_XTINY` | 18 px of glyph; rows at an 18 px pitch are tight but readable |
| Glance | 164x62; the ring leaves about 88 px on the left |
| Widget memory | 64 KB; 7.1 KB free in the drink menu with 3 drinks (release) |
| `Dc.setAntiAlias` | does not exist: calling it crashes the Timeline |

## Approaches

- **A. Caffeine number in the window.** *Chosen by Jan, 2026-12-28.* Uses the
  watch as intended and frees a line on the main screen. Most layout work.
- **B. Logo in the window.** Simpler, but wastes the most visible spot and
  squeezes the number and lists into the remaining height.
- **C. Smallest change.** Shift only what is covered. Quickest, but off-center.

## Design

![Mockup on the simulated Instinct 2X](2026-12-28-instinct2-layout-mockup.png)

The mockup is a static drawing. Two known corrections to it: the highlight bar
moves 2 px down so descenders are not clipped, and the glance number moves
clear of the top-left corner.

### Every full screen

- **Window:** current level in `FONT_NUMBER_MILD`, `mg` below in `FONT_XTINY`.
  From 1000 mg up, the number alone, centered.
- **Left of the window:** title on line 1 (center y 33), detail on line 2 (y 52).
- **Content** starts at y 76, below the ring.
- **Limit mark** instead of color: ` !` from 80 % of the daily limit, ` !!` at or
  over it, same thresholds as `Util.intakeColor`.
- **Text** is always white on black; the selected row is black on white.

| Screen | Line 1 / line 2 | Content |
|---|---|---|
| Main | `Caffeine` / `now` | outlined intake bar, safe-sleep line, intake line with limit mark |
| Timeline | `Timeline` / empty | curve without fill, axes, dashed sleep-safe line, now marker, drink dots, time labels |
| Today's drinks | `Today` / day total with mark | 4 rows, ▼ below |
| History | `History` / empty | 14 bars with dashed limit line, 2 day rows, ▼ below |
| Day detail | short date / day total with mark | 4 rows, ▼ below |

- **Main:** a line wider than the screen wraps onto a second line at a space
  (`Safe tomorrow 10:07 PM` is 179 px). "Press to add drink" is left out: it does
  not fit the cut corners, and START is the usual button.
- **Timeline:** "Now: 120 mg" is left out, because the window shows it. The
  graph is 106 px wide. A time label that would touch its neighbor is skipped
  (French `maint.` is the likely case).
- **History:** the limit line is drawn black where it crosses a white bar.
- **Lists:** while scrolled, ▲ is drawn at the left, between line 2 and the
  first row. `RowFit` also needs the width left by the cut bottom corners.
- **Empty and expired messages** wrap onto two lines.
- **Menus** are drawn by the system, which shows the launcher icon in the
  window. The current icon turns to noise there, so these two watches get a
  62x62 black-and-white one.

### Glance

Number with `mg` and limit mark, a thin outlined bar 86 px wide, then the status
text wrapped onto two lines left of the window (`Tomorrow` / `06:51`). The window
is left to the system. The limit mark is dropped if the line has no room.

### New strings

Existing titles are too wide next to the window (`Kofeiiniaikajana` is 117 px).
Three new rows in the translation sheets, each at most 83 px; `History` and
`now` are reused. The non-English words are drafts, and Finnish goes to Juha.

| Key | en | cs | fi | de | fr |
|---|---|---|---|---|---|
| `NarrowCaffeine` | Caffeine | Kofein | Kofeiini | Koffein | Caféine |
| `NarrowTimeline` | Timeline | Průběh | Aikajana | Kurve | Courbe |
| `NarrowToday` | Today | Dnes | Tänään | Heute | Aujourd'hui |

German uses `Kurve` because `Verlauf` is already the History title.

## How it is built

- **Separate layout at compile time.** The drawing parts that differ exist
  twice, annotated `(:plain)` and `(:window)`. `base` excludes `window`; the two
  Instincts exclude `plain`. Checked with a trial build: each watch contains only
  its own version. `test.jungle` and `store.jungle` need the same lines.
- **Shared code stays shared:** selection, scrolling, delegates, model, storage.
  Row counts and positions come from the annotated layout, because scrolling
  depends on them.
- **Common window drawing** (number, two header lines, wrapping, limit mark) goes
  in one new `(:window)` module, except what the glance needs, which is also
  marked `(:glance)`.
- **Icon:** `resources-window/`, added to `resourcePath` for the two Instincts
  only. Checked: the language folders are still picked up.
- **Timeline** calls `setAntiAlias` only when `dc has :setAntiAlias`.

**Depends on** the Timeline time-limit fix (`CaffeineModel.getLevels`), because
these watches have the same short limit as the fenix 6.

## Testing

- Unit tests on `instinct2x` as well as `vivoactive5` and `fenix6`: wrapping,
  limit mark thresholds, visible rows and scrolling, row width in the cut corners.
- A width test: every string placed beside the window fits, in each language.
- Simulator pass over every screen, menu and the glance on both Instincts in all
  five languages, 12h and 24h. `tools/sim-matrix.ps1` recognizes History by its
  green bars, so it needs another check for 1-bit screens.
- Memory, release build: at least 7 KB free in the drink menu with 3 drinks (no
  worse than today) and at least 4 KB with 24. No growth on `fenix6`.
- One regression pass on `fenix6` and `vivoactive5`: screens look unchanged.
- Before release, ask the requester to try a sideload build, since we have no Instinct.

## Release notes and docs

Update the watch count and list in `README.md`, `CLAUDE.md` and the store
listings, and add the `(:plain)` / `(:window)` rule to `CLAUDE.md`.

## Left to the builder

Exact pixel positions, module and helper names, and the icon drawing.
