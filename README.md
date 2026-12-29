<p align="center">
  <img src="resources/assets/hero-1440x720.png" alt="HalfLife Caffeine — Know when your coffee actually wears off">
</p>

# HalfLife Caffeine

[![Connect IQ Store](https://img.shields.io/badge/Connect%20IQ%20Store-Install-3DDBA8.svg)](https://apps.garmin.com/en-US/apps/7f81c51f-3f4c-486b-b38f-444ac962df47)
[![License: MIT](https://img.shields.io/badge/License-MIT-3DDBA8.svg)](LICENSE)
[![Platform: Garmin Connect IQ](https://img.shields.io/badge/platform-Connect%20IQ%203.2%2B-1A2332.svg)](https://developer.garmin.com/connect-iq/)
[![Release](https://img.shields.io/github/v/tag/jame581/HalfLifeCaffeine?label=release&color=3DDBA8)](https://github.com/jame581/HalfLifeCaffeine/releases)

A free Garmin Connect IQ widget that tracks caffeine intake and models its decay using the established 5.7-hour pharmacokinetic half-life, so you always know how much caffeine is still active — and when you'll be safe to sleep.

## Features

- **Glance view** — current caffeine level, when it's safe to sleep, and today's intake against your daily limit as a bar
- **Summary screen** — large mg display, progress bar toward daily limit, intake vs. limit, and the clock time when it's safe to sleep ("Sleep safe at 22:07", "Safe tomorrow 16:37" after a late coffee; a countdown if you prefer, in the app settings)
- **Bedtime preview** — the Add Drink menu shows, under each drink, how much caffeine you'd still have at bedtime if you drank it now
- **Timeline graph** — press START (or tap) to look 4, 8 or 12 hours ahead (with 2–6 hours of history), with dose markers, area fill, bedtime marker, and a prominent NOW indicator
- **Today's drinks** — interactive log with cursor selection. SELECT to open an action menu: **edit time** by preset offset (−15 min through −3 hours, or +15/+30 min for fine-tuning) or **delete** a mis-tapped entry instantly
- **History view** — 14-day caffeine bar chart with daily-limit reference line. Pick any day to see the drinks logged that day (per-drink detail for the last 14 days, daily-total-only for older days, going back 90 days)
- **12 drink presets** — Espresso, Americano, Drip Coffee (S/L), Latte, Green Tea, Black Tea, Red Bull, Monster, Cola, Dark Chocolate, Pre-Workout. Add, rename, and remove from the phone companion.
- **Daily limit alerts** — gentle vibration at 80%, stronger alert at 100%
- **Safe-to-sleep level** — set the level below which it's safe to sleep (25–100 mg, default 50); the summary, glance, timeline line and notification follow it
- **Safe-to-sleep notification** — fires when caffeine drops below that level within 2 hours of your bedtime
- **12h or 24h** — times follow your watch's clock setting (22:07 or 10:07 PM; the lists on Instinct 2 shorten it to 10:07p)
- **Phone companion** — manage presets, adjust limits and bedtime, view history and trends inside the Garmin Connect app
- **Two-way sync** — drinks stream to the phone (full-day replace-day resync so edits and deletes stay consistent); settings and preset edits stream back to the watch
- **Configurable half-life** — adjust caffeine half-life from 3 to 10 hours (default 5.7h) to match your own metabolism, via the phone companion
- **Navy or Black theme** — choose a Navy (default) or Black background via the phone companion (Instinct 2 and 2X are always white on black)
- **Instinct 2 / 2X layout** — made for their black-and-white screen, with the current level in the round window
- **Touch or buttons** — every screen works with swipes and taps, or with the UP/DOWN/START buttons on watches without touch
- **Five languages** — English, Czech, Finnish, German and French (see [Languages](#languages))
- **100% free, no ads, no tracking, no accounts** — all data stays on your watch and phone

## Screens

<p align="center">
  <img src="screenshots/widget.png" alt="Glance view" width="230">
  <img src="screenshots/detail-1.png" alt="Summary screen" width="230">
  <img src="screenshots/detail-2.png" alt="Timeline graph" width="230">
</p>
<p align="center">
  <img src="screenshots/detail-3.png" alt="Today's drinks log" width="230">
  <img src="screenshots/add-coffee.png" alt="Drink menu" width="230">
  <img src="screenshots/detail-4.png" alt="History" width="230">
</p>

On Instinct 2 and 2X:

<p align="center">
  <img src="screenshots/instinct2-main.png" alt="Main screen on Instinct 2X" width="230">
  <img src="screenshots/instinct2-timeline.png" alt="Timeline on Instinct 2X" width="230">
  <img src="screenshots/instinct2-history.png" alt="History on Instinct 2X" width="230">
</p>

## Install

**From the Connect IQ Store**
Install directly on your watch via [apps.garmin.com/en-US/apps/7f81c51f-3f4c-486b-b38f-444ac962df47](https://apps.garmin.com/en-US/apps/7f81c51f-3f4c-486b-b38f-444ac962df47) or search "HalfLife Caffeine" in the Connect IQ store.

**Sideload the pre-built release**
1. Download the `.prg` for your watch from the [Releases page](https://github.com/jame581/HalfLifeCaffeine/releases). Each `.prg` fits one model; for any other watch use the store. (The `.iq` is the store package and cannot be copied to a watch.)
2. Connect your watch via USB
3. Copy the `.prg` to `GARMIN/APPS/`
4. Disconnect and find the widget in your widget loop

## Supported Devices

96 watches across these families:

- **Vivoactive** 4, 4S, 5, 6
- **Venu** 2, 2 Plus, 2s, 3, 3s · **Venu 4** (41mm, 45mm) · **Venu Sq** 2, 2m
- **Forerunner** 70, 165 (+ music), 170 (+ music), 245 (+ music), 255 (+ music, s, sm), 265, 265s, 570 (42mm, 47mm), 745, 945, 945 LTE, 955, 965, 970
- **Fenix** 6, 6s, 6 Pro, 6S Pro, 6x Pro, 7, 7s, 7x · **Fenix 7 Pro** family (regular, s, x, no-WiFi, x no-WiFi) · **Fenix 8** (43mm, 47mm, Solar 47mm/51mm, Pro 47mm) · **Fenix 9** (43mm, 47mm) · **Fenix 9 Pro** (43mm, 47mm, 51mm, Solar 47mm/51mm) · **Fenix E**
- **Epix** 2 · **Epix 2 Pro** (42mm, 47mm, 51mm)
- **Enduro** 1, 3, 4
- **Instinct 2, 2X** · **Instinct 3 AMOLED** (45mm, 50mm) · **Instinct Crossover AMOLED**
- **Approach** S50, S70 (42mm, 47mm), S72 (43mm, 47mm)
- **Descent** G2, Mk2, Mk2i, Mk2 S, Mk3 43mm, Mk3i (43mm, 51mm)
- **D2** Air X10, Mach 1, Mach 2, Mach 2 Pro
- **MARQ** Adventurer, Athlete, Aviator, Captain, Commander, Driver, Expedition, Golfer · **MARQ Gen 2** (all editions incl. Aviator)

Requires Connect IQ API 3.2+ (for glance views). See `manifest.xml` for the authoritative product list.

## Languages

English, Czech, Finnish, German and French. Finnish was translated by a native speaker. Czech, German and French are drafts that no native speaker has reviewed yet; corrections are welcome.

To add or fix a translation, see [`translations/README.md`](translations/README.md).

## Development

### Prerequisites
- [Connect IQ SDK 9.1+](https://developer.garmin.com/connect-iq/sdk/)
- VS Code with the Monkey C extension
- A developer key (`openssl genrsa -out private_key.pem 4096 && openssl pkcs8 -topk8 -inform PEM -outform DER -in private_key.pem -out private_key.der -nocrypt`)

### Build & run
VS Code: **Run → Run App** (select target device from the list).

CLI:
```bash
monkeyc -f monkey.jungle -d vivoactive5_sim -y path/to/developer_key -o bin/CoffeTracker.prg -w -r
```
`-r` makes a release build, which needs ~8 KB less memory on small watches such as the fenix 6. Use it for any `.prg` you sideload.

### Release build (all devices)
```bash
monkeyc -e -r -f monkey.jungle -y path/to/developer_key -o bin/HalfLifeCaffeine.iq
```

### Run tests
`(:test)` annotated functions in `test/` — run them with `pwsh tools/run-tests.ps1` (builds with `test.jungle` and runs in the simulator). **Run → Run Tests** in VS Code uses `monkey.jungle`, which does not include `test/`, so it runs no tests.

## Project Layout

```
source/            Monkey C source
├── HalfLifeCaffeineApp.mc   Entry point, manager wiring
├── CaffeineModel.mc          Decay math and projections
├── StorageManager.mc         Persistence layer (14-day doses + 90-day daily totals)
├── DrinkPresets.mc           Preset list (defaults + phone sync)
├── AlertManager.mc           Daily limit and sleep notifications
├── SyncManager.mc            Phone companion sync (replace-day mode)
├── Util.mc                   Formatting helpers
├── Colors.mc                 Palette constants
├── GlanceView.mc             At-a-glance view
├── SummaryView.mc            Main screen
├── TimelineView.mc           Graph
├── LogView.mc                Today's drinks (cursor + select to edit/delete)
├── HistoryView.mc            14-day chart + day list
├── DayDetailView.mc          Per-day drill-down
├── EditDrinkMenuDelegate.mc  Edit / delete action menu for a logged drink
├── EditTimeMenuDelegate.mc   Preset time-offset picker
├── ListArrows.mc / RowFit.mc List scroll arrows; fitting rows to round screens
├── MonthNames.mc             Translated month names for dates
├── WindowFrame.mc / NarrowText.mc  Instinct 2 / 2X: round window layout, short texts
└── ...Delegate.mc            Other input handlers

resources/
├── drawables/     Launcher icon (SVG) + drawables.xml
├── properties.xml User setting defaults
├── settings.xml   Garmin Connect settings UI
└── strings.xml    English strings (generated from translations/)
resources-<lang>/  Translated strings (fin, ces, deu, fre; generated)
resources-window/  Launcher icon for Instinct 2 / 2X

translations/      One CSV sheet per language — source of truth for all strings

companion/
└── settings/      HTML/JS phone companion (runs inside Garmin Connect)

test/              Monkey C unit tests (built with test.jungle)
demo/              Demo drinks for store screenshots (built with store.jungle)
tools/             PowerShell: run-tests, build-translations, sim-matrix

docs/
├── superpowers/   Design specs and implementation plans, one pair per release
└── store-listing*.md  Store copy per language (mirrors the live listing)
```

See [`CLAUDE.md`](CLAUDE.md) for deeper architecture notes (glance vs. full-view process split, persistence conventions, message protocol, domain invariants).

## Caffeine Model

- **Half-life:** 5.7 hours by default (user-configurable 3–10h via phone companion)
- **Formula:** `current_mg = dose_mg × 0.5^(elapsed_seconds / half_life_seconds)`
- **Sleep-safe threshold:** 50 mg by default (25–100 mg in the app settings)
- **Default daily limit:** 400 mg (FDA guideline; user-configurable)
- **Retention:** 14 days of per-dose detail + 90 days of daily totals (rolled up overnight, drives the History bar chart)

## Contributing

Issues and PRs welcome. If you're adding a feature, keep in mind:
- New classes reachable from the glance view need the `(:glance)` annotation
- Dictionary values do not round-trip through `Application.Storage`; serialize to arrays (see `StorageManager.saveDoses`)
- Follow the existing manager pattern — add managers in `HalfLifeCaffeineApp.initializeManagers()` and persist in `onStop` if their state is in-memory only

## License

[MIT](LICENSE)

## Credits

Built with the [Connect IQ SDK](https://developer.garmin.com/connect-iq/). Caffeine half-life figure of 5.7 hours drawn from published pharmacokinetic studies of healthy adults.
