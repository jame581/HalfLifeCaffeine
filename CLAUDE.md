# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

**HalfLife Caffeine** — a Connect IQ widget for Garmin watches that tracks caffeine intake and models its exponential decay (5.7h half-life). The repo folder is still named `CoffeTracker` (original name, taken on the Connect IQ store). The app ID in `manifest.xml` is authoritative for store publishing.

Entry class: `HalfLifeCaffeineApp` (`source/HalfLifeCaffeineApp.mc`). Widget type, `minApiLevel 3.2.0`, 96 watches (`manifest.xml` is the list; vivoactive5 is the reference device).

Live on the Connect IQ store since 2026-04-24: https://apps.garmin.com/en-US/apps/7f81c51f-3f4c-486b-b38f-444ac962df47

## Build & test

Monkey C projects are built through the VS Code Monkey C extension, not a CLI task runner; launch configs are in `.vscode/launch.json` (**Run App**, **Run App with Debug**, **Run Tests**). Tests live in `test/`, one `<Area>Test.mc` per manager or behaviour (model, storage, presets, sync, navigation, timeline range, row fit, util, Instinct window layout). Simulator devices are installed under `%APPDATA%/Garmin/ConnectIQ/Devices/`.

`monkey.jungle` compiles only `source/` and excludes the `test` annotation, so its builds — including **Run Tests** in VS Code — contain no tests. Run the tests with `pwsh tools/run-tests.ps1` (builds with `test.jungle`, which adds `test/`, then runs them in the simulator; no mouse input; exit code 0 when all pass). Test functions must be tagged `(:test)`. Tests that use "now" can fail when run in the first hour after local midnight.

`pwsh tools/sim-matrix.ps1` walks every screen in the simulator per device and language and writes contact sheets to `bin/sim-matrix/`. It takes over the mouse while it runs (the simulator ignores synthetic input). With `-Demo` it builds `store.jungle` instead, which adds `demo/DemoData.mc` (two weeks of believable drinks, seeded once into empty storage through the `(:demo)` `seedDemoData` hook; `monkey.jungle` and `test.jungle` exclude `demo` and get the empty `(:nodemo)` one), and also writes each screen cropped to the display to `bin/sim-matrix/store/` for the store listing (`pwsh tools/sim-matrix.ps1 -Devices vivoactive5 -Langs en,cs,fi -Demo`).

### CLI builds

Developer key lives at `D:/Garmin/Key/developer_key` (DER, not in repo, not regenerable without re-registering with the store).

`monkeyc` is not on PATH. Resolve it from the current SDK first (PowerShell):
```
$mc = Join-Path (Get-Content "$env:APPDATA\Garmin\ConnectIQ\current-sdk.cfg").Trim() 'bin\monkeyc.bat'
```

Single-device (for simulator/sideload; `-r` is a release build, which uses ~8 KB less memory than a debug build on fenix6 — always use it for a `.prg` handed to users):
```
& $mc -f monkey.jungle -d vivoactive5_sim -y D:/Garmin/Key/developer_key -o bin/CoffeTracker.prg -w -r
```

Multi-device release `.iq` (all devices in `manifest.xml`; `-r` as for the `.prg`, used since v1.7.0):
```
& $mc -e -r -f monkey.jungle -y D:/Garmin/Key/developer_key -o bin/HalfLifeCaffeine.iq
```

## Architecture

### Two execution contexts

The widget runs in **two separate processes** that do not share in-memory state:

1. **Glance process** — renders the at-a-glance tile. Only code annotated `(:glance)` is linked into this process. Managers initialized in `getInitialView()` are **not available here**. `GlanceView.onUpdate()` works around this by instantiating `StorageManager` + `CaffeineModel` fresh and loading doses directly from storage. Below the number it draws today's intake against the daily limit as a bar (`Util.getDailyLimit`, `Util.intakeColor`).
2. **Full-view widget process** — launched when the user taps into the widget. `HalfLifeCaffeineApp.initializeManagers()` runs lazily on first `getInitialView()` call and wires up all managers.

When adding a class that must be reachable from the glance, annotate the class with `(:glance)` (see `CaffeineModel`, `StorageManager`, `Util`, `Colors`). Forgetting this causes link-time errors only for glance builds.

### Manager wiring (full-view process)

`HalfLifeCaffeineApp` owns five managers, initialized together in `initializeManagers()`:

- `StorageManager` — persistence layer for doses (14-day retention) + daily totals (90-day retention).
- `CaffeineModel` — domain logic: dose list, decay math (`0.5^(elapsed/HALF_LIFE)`), projections, `getMinutesToSafe()` binary search.
- `DrinkPresets` — user-editable drink menu, persisted separately. Defaults baked into `getDefaults()`.
- `AlertManager` — fires vibrations for 80%/100% limit + safe-to-sleep (once per day, tracked by `_*FiredDate`).
- `SyncManager` — bidirectional phone sync via `Communications`.

`onPhoneMessage` is registered in `initializeManagers()` and delegates to `SyncManager.handlePhoneMessage()`.

### Persistence: two stores, two conventions

- **`Application.Properties`** — typed user settings defined in `resources/properties.xml` + `resources/settings.xml` (daily limit, bedtime, alert toggles, `halfLifeHours` float default 5.7 clamped to [3, 10]h, `theme` number 0 = Navy default / 1 = Black) and the drink presets (`presets` array, read by `DrinkPresets.loadFromProperties`, reloaded in `onSettingsChanged`). Mirrored from the phone companion.
- **`Application.Storage`** — app state (doses, daily totals). Keys are private constants on each manager.

**Dictionaries do not round-trip reliably through Storage.** `StorageManager.saveDoses` serializes dose dicts to arrays of primitives (`[mg, time, name]`) and rehydrates on load. Keep this convention when adding persisted state.

### Daily-totals roll-up

Two persistent stores with different retention:

- **Doses** — full dose records in two keys. `doses` holds the recent ones (from yesterday's local midnight or the decay tail of the timeline's longest past window (6 h) cut at 7 half-lives of the current setting, whichever is earlier — `StorageManager.recentWindowStart` with `CaffeineModel.getArchiveCutoff`; raising the half-life later ignores archived tails, under 1 mg per dose; yesterday must stay whole because an edit across midnight syncs it to the phone as replace-day): the glance and `CaffeineModel` read only this key. Older doses live one key per local day (`"arch" + ymd`, index in `archDays`), kept 14 days and read only by `DayDetailView`. `StorageManager.archiveOldDoses` moves doses across in `initializeManagers()`, after the roll-up (which reads only `doses`); it skips rows already archived, so a crash between its two writes doubles nothing. The split keeps memory flat on small watches: a dose record in memory costs ~160 B, and fenix6's full view has ~12 KB free with 24 doses in a release build (~4.5 KB in a debug build, where 60 doses ran out of memory). v1.4.0's code costs ~8 KB more than v1.3.1 there, so keep the window small; build sideload `.prg` files with `-r`. v1.7.0 costs about 1 KB more again: with the drink menu open fenix6 has 6.5 KB free with 3 drinks and 3.0 KB with 24, instinct2x 6.9 and 3.4 KB (release builds). Known limit on fenix6 with 90 days of totals: 40 recent doses with 18-character names work, with 56 the app starts but History runs out of memory.
- **Daily totals** (`dailyTotals` key, 90-day retention) — one flat Number list, oldest first: ymd, totalMg, doseCount, ymd, … `HistoryView` appends today to it and reads it through `ymdAt`/`mgAt` (day 0 = today) for the bar chart and day list; keep it flat, also in memory. Until v1.6.1 every day was an array of its own: writing 90 of them ran 64 KB watches (fenix 6) out of memory in the first roll-up of a day, and so at every open. `loadDailyTotals` converts such a list.

`StorageManager.rollUpYesterday(doses, now)` is idempotent and runs from both `initializeManagers()` and `onStop()`. It uses `lastRolledYmd` to avoid re-rolling completed days. At start it is called with `null` doses, before the model's list is loaded: it reads the stored doses itself and drops them before writing the totals, because 90 days of totals plus some 36 doses in memory ran 64 KB watches out of memory at every open. `DayDetailView` lists a day's doses from the archive plus the model (a day can straddle the two) and takes the total from `dailyTotals` (live for today); it shows "Details expired after 14 days" when no doses are left.

**`ymd` arithmetic is NOT calendar-safe.** `computeRollup` hops from local midnight to local midnight (`Util.midnightEpochFor(dayStart + 129600)`) and derives `ymd` from each epoch — never `ymd + 1`, which breaks at month/year boundaries, and never `+ 86400`, which repeats or skips a day when the clocks change. It visits only days with a dose: walking each day of a 300-day break tripped the watchdog of fenix 6. A day that already has a row keeps it (the roll-up reads only the recent `doses` key, so re-rolling an archived day would count fewer). `rollUpYesterday` rolls the last marked day once more (Storage flag `localDayFix`) because pre-1.4.0 builds cut days at 00:00 UTC and, west of UTC, never rolled the marked day.

### Phone companion protocol

The companion app lives in `companion/settings/` (a single-page web app served by the Connect IQ mobile app). Messages are JSON objects with a `"type"` discriminator:

- **Watch → phone** (`SyncManager.syncDayToPhone(doses, ymd)`): `{type: "drinks", mode: "replace-day", ymd: 20260518, data: [{mg, time, name}, ...]}`. The full dose list for `ymd` is sent (not an incremental delta). Companion is expected to drop existing `drinkHistory` entries matching `ymd` and append the new list. Triggered on `logDrink`, `removeDose`, and `adjustDoseTime` (the last fires twice on cross-midnight edits — once per affected day). The pre-v1.2.0 incremental `syncToPhone`/`lastSyncTime` flow is gone; companion preserves a legacy append branch for old watch firmware (no `mode` field).
- **Phone → watch** (`SyncManager.handlePhoneMessage`): `{type: "settings", dailyLimit?, bedtimeHour?, bedtimeMinute?, alertLimitWarning?, alertLimitReached?, alertSafeToSleep?, halfLifeHours?, sleepSafeMg?}`. Each field writes its own Property (`sleepSafeMg` through `Util.sanitizeSleepSafeMg`). Presets reach the watch through the `presets` setting, not this message. The companion page itself saves through `ciq://settings?…`, which the Connect IQ mobile app writes to Properties without passing through `handlePhoneMessage`, so settings that need a range are clamped on read (`Util.getSleepSafeMg`, `Util.getDailyLimit`, `Util.getHalfLifeSeconds`).

### Instinct 2 / 2X: the `(:window)` build

`instinct2` and `instinct2x` have a 176×176 1-bit screen with a round window at the top right (62×62 at x 113, y 0), no touch, and 64 KB of widget memory. Code that differs exists twice, annotated `(:plain)` (every other watch) and `(:window)` (these two); the jungles exclude one of the two per device, so a change to one half usually needs the same change in the other. Everything else is shared.

- `WindowFrame` draws what every full screen has there: the current level in the window, two short lines left of it, list rows and arrows. The ring hides x > 100 down to y 75; the bottom corners are cut from y 135 (`rowWidth`).
- No colors: `Colors` is white on black, a selected row is inverted, and `NarrowText.limitMark` (` !` from 80 %, ` !!` at the limit) stands in for amber and red.
- List rows show a 12-hour time as `10:07p` (`RowFit.rowTime`); with "PM" a drink name kept four letters.
- `NarrowText.wrap` breaks text over at most two lines. The `Narrow*` strings are the short titles, at most 83 px wide.
- `resources-window/` overrides the launcher icon, which menus show inside the window.
- Tests for this layout are tagged `(:test, :window)`, tests that assert row positions of the normal layout `(:test, :plain)`. Run both: `pwsh tools/run-tests.ps1 -Device instinct2x` and the default device.
- `testShortTitlesFitBesideWindow` and `testGlanceStatusFits` check the simulator's current language only; after changing those texts run them once per language.

### View navigation

Linear swipe chain of four views, plus one modal drilldown:

- `SummaryView` ↔ `TimelineView` ↔ `LogView` ↔ `HistoryView` (each with its own delegate)
- Transitions use `switchToView` so they don't accumulate on the stack. `HistoryView` is terminal — its `onSwipe` swallows SWIPE_UP and DOWN on the oldest day is a no-op.
- SELECT from `SummaryView` pushes a `Menu2` of drink presets (`DrinkMenuDelegate`), which calls `app.logDrink(index)` and pops. Each item's sub-label shows the drink's mg and the total at the next bedtime if taken now (`CaffeineModel.getLevelWithDose`, string `MenuBedPreview`).
- SELECT (or a tap) on `TimelineView` cycles the graph window 4h → 8h → 12h (`TimelineView.RANGES`: hours past, hours future, sample step), remembered in Storage key `timelineRange`; `TimelineDelegate` holds a view reference. The range table is a `static var`: a class `const` is not reachable from a `static function` at runtime (Symbol Not Found). Each row's step must divide both its past and future window (`testTimelineRangesDivideEvenly`): the curve is a flat Float list (`TimelineView.buildCurve`, sample `i` at minute `-past*60 + i*step`), and the "now" sample is `past*60/step`.
- SELECT (or a tap on a row or chart bar) from `HistoryView` **pushes** (not switches) `DayDetailView` for that day — modal, BACK to return. `DayDetailDelegate` handles the page behaviors itself: UP/DOWN and vertical swipes scroll the drinks a page at a time (▲ takes the date's place while scrolled), as do taps on the arrows.
- UP/DOWN buttons on `HistoryView` and `LogView` move the cursor selection via `view.moveSelection(±1)`; each delegate holds a view reference to forward keys. Past either end of the list they page on (Log: UP on the first row → Timeline, DOWN on the last → History; History: UP on the newest day → Log), so watches without touch reach every screen. Swipes page in `onSwipe`. **On most watches UP/DOWN carry the `previousPage`/`nextPage` behaviors: `BehaviorDelegate` calls `onPreviousPage`/`onNextPage` first and passes the key to `onKey` (a swipe to `onSwipe`) only when they return false.** So the Log and History delegates return false from both; returning true there swallows the buttons (the cursor never moved on fr255s/fenix 7 before v1.4.0). Taps go the same way: a tap and the START button reach `onSelect` first, so both delegates decline there; `onTap` opens the tapped row (History also maps taps on the 14-bar chart to their day) via `HistoryView.indexAt` / `LogView.indexAt`, which share their layout constants with the drawing code, and START opens the selected row from `onKey(KEY_ENTER)`. Both lists scroll to keep the cursor visible, and show ▲/▼ (`ListArrows`) only while rows are hidden that way; tapping one scrolls a page (`scrollPage`, cursor on the last row shown), found by `arrowAt`. Log's ▲ takes the title's place while scrolled; History shows three rows, ▲ between chart and list, ▼ below.
- SELECT from `LogView` opens an action `Menu2` (`EditDrinkMenuDelegate`) with `Edit time` and `Delete`. `Edit time` pushes a second `Menu2` of preset offsets (`EditTimeMenuDelegate`); `Delete` calls `app.removeDose(doseIndex)` and pops. The doseIndex flowing through these delegates is the master `_doses` index, obtained from `LogView.getSelectedDoseIndex()` (which maps cursor position → `_doses` via `getTodayLogIndices`).

### Domain invariants

- Half-life default: 20520s (5.7h), user-configurable via the `halfLifeHours` property (3–10h). `CaffeineModel` holds it in a mutable `_halfLifeSeconds`, injected via `setHalfLifeSeconds(...)` from `Util.getHalfLifeSeconds()` — the model stays free of `Application.Properties`. Sleep-safe threshold: the `sleepSafeMg` property (25–100 mg, default 50), read through `Util.getSleepSafeMg()`, which clamps on every read; used by `AlertManager` (safe-to-sleep vibration), `GlanceView`, `SummaryView` and `TimelineView` (dashed line, and the graph's lowest scale).
- Decay never removes a dose. `CaffeineModel.getCurrentLevel` skips doses older than 10 half-lives (`SKIP_HALF_LIVES`, under 0.1 % left); `getOldestCountedTime` exposes that cutoff for the glance's `loadDosesSince` and the archive boundary. Before v1.4.0 a decay prune dropped doses below 1 mg, so per-drink history vanished after about two days.
- `getMinutesToSafe` binary-searches over the next 24h in 1-minute steps; returns 0 if already below threshold.
- Bedtime logic in `Util.getBedtimeEpoch` rolls forward a day if today's bedtime has passed.
- **Local times are built with `Util.localTimeOnDay` / `Util.midnightEpochFor`, never by feeding `Gregorian.info` fields into `Gregorian.moment`.** `info` returns local fields, `moment` reads its fields as UTC; mixing them put "midnight" at 02:00 in UTC+2 and hid drinks logged before that from today's total and log (fixed in v1.4.0).

## Conventions

- All `.mc` files use single-quoted Monkey C syntax and typed imports (`import Toybox.*`).
- `Util` is a **module**, not a class — call as `Util.formatMg(...)`.
- `Colors` is also a module — shared palette (`ACCENT 0x3DDBA8`, plus semantic aliases). `BG`, `TRACK`, and `AXIS` are runtime `var`s set by `Colors.applyTheme()`, which reads the `theme` property (0 = Navy default, 1 = Black); the rest of the palette is `const`. `applyTheme()` is called in both processes: `initializeManagers` and `GlanceView.onUpdate`, and again on `onSettingsChanged`. Use `Colors.ACCENT` (and friends), not hex literals.
- Prefer extending the existing manager set over adding new globals; add new manager wiring in `initializeManagers()` and remember `onStop` persistence if state is in-memory only.

### Localization

- **`translations/*.csv` is the source of truth** for every user-visible string (watch, phone settings, companion page). `resources/strings.xml`, `resources-<lang>/strings.xml` and the `I18N` block in `companion/settings/index.html` are generated by `pwsh tools/build-translations.ps1` and must not be edited by hand. The app name (`AppName`, referenced by `manifest.xml`) is a sheet row too: Finnish watches show `Kofeiinilaskuri`; the other sheets fill in `HalfLife Caffeine` until a native speaker picks a name. The store title is set per language in the developer dashboard (`docs/store-listing.<lang>.md`), not from resources.
- To add a string: add a row to `translations/en.csv`, run `pwsh tools/build-translations.ps1 -Sync`, then use `Rez.Strings.<Key>`. A language that is already built (`resources-<lang>/` exists) keeps building with the English text for the new row and prints a `WARNING`; fill in its sheet before release and run with `-Require de,fr` to make missing translations an error. After changing the generator, run `pwsh tools/test-translations.ps1`. Views load strings once in `initialize()`, never in `onUpdate`.
- `max` in the sheets is measured on the filled-in text: rows with `$1$` placeholders carry a `sample` in `en.csv` (`{duration}` expands to a worst-case duration in that language's units, `{month}` to that language's longest `Month` row). Dates use the sheets' `Month1`–`Month12` rows via `MonthNames.load()` (in `initialize()`), never the system's month names (mis-decoded in Czech).
- **Anything the glance draws needs `glance` in its `where` column** (emits `scope="glance"`). Unscoped strings do not exist in the glance process.
- Sentences with values use `Lang.format` templates (`$1$`), never string concatenation; word order differs per language.
- Sheet codes `fi`/`cs`/`de`/`fr` map to resource qualifiers `fin`/`ces`/`deu`/`fre`. A language goes into `manifest.xml` only when its sheet is complete. Currently `manifest.xml` declares `fin` (native-speaker translation), `ces`, `deu` and `fre` (unreviewed drafts).
- Default drink names are read from resources **only when seeding an empty preset list**; stored names are plain text and are never re-translated.
- The build warning `String resource '…' specifies the 'glance' resource scope, but app type 'widget' does not support glances` on `vivoactive4`/`vivoactive4s` is expected and accepted: those watches have no glance, the scope is ignored there, and the strings stay available to the full view.

### SDK 9.x gotchas (hard-won on 9.1.0, still true on 9.2.0)

- **Entry point is `getInitialView()`, not `getView()`.** Legacy `getView()` compiles but silently fails — symptom is the IQ crash icon on tap-through from glance. This was THE widget-to-view crash fix.
- **`import Toybox.*`, not `using Toybox.*`.** `using` broke type resolution for basic `Lang` types in 9.1.0. `import` brings types into scope automatically.
- **`manifest.xml` uses `minApiLevel`, not `minSdkVersion`.** Renamed in SDK 9.x.
- **Drawing coordinates must be integers.** `height * 0.18` returns a Float and crashes `drawText`/`fillRectangle` on-device. Use integer math (`height * 18 / 100`).
- **Type annotations in function signatures are mostly omitted.** Adding them triggered an error storm in 9.1.0. The resulting "Cannot determine container access" warnings are cosmetic and accepted — don't try to fix them with `as Dictionary<...>` annotations.
- **Round-screen safe area:** Vivoactive 5 is 390×390 round. Content in the outer ~15% gets clipped; TimelineView/LogView inset to 18–82% horizontal and vertical. Log and Day Detail rows with free-text drink names go through `RowFit.line`, which fits the row to the circle's width at that height: it drops the double spaces, then cuts the name with "…". Use it for any new row that shows a user-entered name.
- **`Dc.setAntiAlias` does not exist on Instinct 2 / 2X** (compiles, then crashes with "Symbol Not Found"); guard it with `dc has :setAntiAlias`.
- **Unit tests run without the watchdog.** A drawing loop that passes in tests can still be killed on a watch whose limit is 120000 (Instinct 2, fenix 6, fr245, fr255). Keep work per redraw independent of doses × samples (`CaffeineModel.getLevels`) and try a day with 24 or more drinks in the simulator.
