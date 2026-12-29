import Toybox.Test;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Layout of the 1-bit watches with a round window (Instinct 2 / 2X).
// (:window) keeps these tests out of every other watch's test build.

(:test, :window)
function testWindowPaletteIsBlackAndWhite(logger) {
    Colors.applyTheme();
    return Colors.BG == 0x000000 && Colors.TRACK == 0x000000
        && Colors.TEXT_DIM == 0xFFFFFF && Colors.TEXT_SECONDARY == 0xFFFFFF
        && Colors.ACCENT == 0xFFFFFF && Colors.WARNING == 0xFFFFFF
        && Colors.DANGER == 0xFFFFFF && Colors.AXIS == 0xFFFFFF;
}

// Stands in for a font: every character is 8 px wide.
(:test, :window)
class EightPx {
    function initialize() {
    }

    function width(text) {
        return text.length() * 8;
    }
}

(:test, :window)
function testLimitMark(logger) {
    return NarrowText.limitMark(0, 400).equals("")
        && NarrowText.limitMark(319, 400).equals("")
        && NarrowText.limitMark(320, 400).equals(" !")
        && NarrowText.limitMark(399, 400).equals(" !")
        && NarrowText.limitMark(400, 400).equals(" !!")
        && NarrowText.limitMark(900, 400).equals(" !!");
}

(:test, :window)
function testWrapFitsOnOneLine(logger) {
    var lines = NarrowText.wrap("Clear", 88, 98, new EightPx().method(:width));
    return lines.size() == 1 && lines[0].equals("Clear");
}

(:test, :window)
function testWrapBreaksAtSpace(logger) {
    var lines = NarrowText.wrap("Tomorrow 06:51", 88, 98, new EightPx().method(:width));
    return lines.size() == 2 && lines[0].equals("Tomorrow") && lines[1].equals("06:51");
}

(:test, :window)
function testWrapLongWord(logger) {
    var lines = NarrowText.wrap("Kofeiiniaikajana", 88, 98, new EightPx().method(:width));
    return lines.size() == 1 && lines[0].equals("Kofeiiniai…");
}

(:test, :window)
function testWrapNeverMoreThanTwoLines(logger) {
    var lines = NarrowText.wrap("aaaa bbbb cccc dddd eeee ffff", 88, 98, new EightPx().method(:width));
    logger.debug(lines.toString());
    return lines.size() == 2 && lines[0].equals("aaaa bbbb") && lines[1].equals("cccc dddd e…");
}

(:test, :window)
function testWindowShowsUnitBelow1000(logger) {
    return WindowFrame.showsUnit(0.0) && WindowFrame.showsUnit(999.4)
        && !WindowFrame.showsUnit(999.6) && !WindowFrame.showsUnit(1500.0);
}

(:test, :window)
function testRowWidthNarrowsInBottomCorners(logger) {
    return WindowFrame.rowWidth(86, 9) == 168
        && WindowFrame.rowWidth(127, 9) == 168
        && WindowFrame.rowWidth(140, 9) == 144
        && WindowFrame.rowWidth(175, 9) == 74;
}

// Checks the simulator's current language; run it once per language.
(:test, :window)
function testShortTitlesFitBesideWindow(logger) {
    var ids = [Rez.Strings.NarrowCaffeine, Rez.Strings.NarrowTimeline,
        Rez.Strings.NarrowToday, Rez.Strings.TitleHistory];
    // Text widths need a Dc; the bitmap's own size does not matter.
    var bitmap = new Graphics.BufferedBitmap({:width => 10, :height => 10});
    var meter = new TextWidth(bitmap.getDc(), Graphics.FONT_XTINY);
    var ok = true;
    for (var i = 0; i < ids.size(); i++) {
        var text = WatchUi.loadResource(ids[i]);
        var width = meter.of(text);
        logger.debug(text + ": " + width);
        if (width > 83) { ok = false; }
    }
    return ok;
}

// "-4h", "now", "+4h", "+8h" under the graph: the half-way label gives way
// when it would touch a neighbor (French "maint." or the 12 h window).
(:test, :window)
function testTimelineSkipsCrowdedLabel(logger) {
    var xs = [36, 71, 106, 142];
    var roomy = TimelineView.visibleLabels(xs, [25, 29, 27, 27]);
    var tight = TimelineView.visibleLabels(xs, [25, 48, 36, 36]);
    return roomy[0] && roomy[1] && roomy[2] && roomy[3]
        && tight[0] && tight[1] && !tight[2] && tight[3];
}

// Four rows of drinks, two of days: the cursor row must stay visible.
(:test, :window)
function testLogWindowScroll(logger) {
    var view = logWithDoses(9);
    for (var cursor = 0; cursor < 9; cursor++) {
        view.selectedIndex = cursor;
        var want = (cursor < 4) ? 0 : cursor - 3;
        if (view.scrollStart(176) != want) {
            logger.debug("cursor " + cursor + ": " + view.scrollStart(176));
            return false;
        }
    }
    return true;
}

(:test, :window)
function testHistoryWindowScroll(logger) {
    var view = historyWithRows(20);
    for (var cursor = 0; cursor < 20; cursor++) {
        var first = view.scrollStart(176);
        if (view.selectedIndex != cursor || first > cursor || cursor >= first + 2) {
            logger.debug("cursor " + cursor + ": " + first);
            return false;
        }
        view.moveSelection(1);
    }
    return true;
}

(:test, :window)
function testDayDetailWindowPaging(logger) {
    var view = new DayDetailView(20261014);
    view.doseCount = 9;
    var seen = [];
    for (var i = 0; i < 3; i++) {
        view.scrollPage(1, 176);
        seen.add(view.firstRow);
    }
    logger.debug(seen.toString());
    return seen[0] == 4 && seen[1] == 5 && seen[2] == 5;
}

// Guards the translations: no status text may lose letters beside the ring.
// Checks the simulator's current language; run it once per language.
(:test, :window)
function testGlanceStatusFits(logger) {
    var clock = "10:07 " + WatchUi.loadResource(Rez.Strings.TimePM);
    var duration = Util.formatDuration(23 * 60 + 59,
        WatchUi.loadResource(Rez.Strings.UnitHour), WatchUi.loadResource(Rez.Strings.UnitMinute));
    var texts = [
        WatchUi.loadResource(Rez.Strings.Clear),
        Lang.format(WatchUi.loadResource(Rez.Strings.GlanceSafeAt), [clock]),
        Lang.format(WatchUi.loadResource(Rez.Strings.GlanceSafeTomorrow), [clock]),
        Lang.format(WatchUi.loadResource(Rez.Strings.GlanceSafeIn), [duration])
    ];
    var bitmap = new Graphics.BufferedBitmap({:width => 10, :height => 10});
    var ok = true;
    for (var i = 0; i < texts.size(); i++) {
        var lines = NarrowText.wrapOn(bitmap.getDc(), Graphics.FONT_XTINY, texts[i], 88, 98);
        logger.debug(lines.toString());
        if (lines[lines.size() - 1].find("…") != null) { ok = false; }
    }
    return ok;
}

// French "maint." is 48 px wide and would touch "-4h": it moves right to
// leave 3 px. Shorter words stay under the marker.
(:test, :window)
function testTimelineNowLabelClearsFirst(logger) {
    return TimelineView.nowLabelX(71, 29, 36, 25) == 71
        && TimelineView.nowLabelX(71, 48, 36, 25) == 75;
}

// Date and amount in a History row must not touch: over the limit and from
// 1000 mg up the amount is wide, and "28. März" is too. Checks the simulator's
// current language; run it once per language.
(:test, :window)
function testHistoryRowFits(logger) {
    var bitmap = new Graphics.BufferedBitmap({:width => 10, :height => 10});
    var dc = bitmap.getDc();
    var template = WatchUi.loadResource(Rez.Strings.DateShort);
    var months = MonthNames.load();
    var totals = [430, 999, 1000, 2457];
    var least = 999;
    for (var m = 1; m <= 12; m++) {
        for (var i = 0; i < totals.size(); i++) {
            var date = Util.formatYmd(20260028 + m * 100, template, months);
            var text = WindowFrame.totalBeside(dc, date, totals[i]);
            var gap = WindowFrame.DAY_RIGHT - WindowFrame.DAY_LEFT
                - dc.getTextWidthInPixels(date, Graphics.FONT_XTINY)
                - dc.getTextWidthInPixels(text, Graphics.FONT_XTINY);
            if (gap < least) { least = gap; }
            if (gap < 5) { logger.debug(date + "|" + text + " gap " + gap); }
        }
    }
    logger.debug("least gap " + least);
    return least >= 5;
}

// Beside a 12-hour time with a space and two letters "Espresso" was cut to
// "Espr…"; the short form leaves room for it.
(:test, :window)
function testRowTimeIsShort(logger) {
    return RowFit.rowTime("10:07 PM").equals("10:07p")
        && RowFit.rowTime("9:03 AM").equals("9:03a")
        && RowFit.rowTime("10:07 odp.").equals("10:07o")
        && RowFit.rowTime("22:07").equals("22:07");
}

(:test, :window)
function testTwelveHourRowKeepsDrinkName(logger) {
    var bitmap = new Graphics.BufferedBitmap({:width => 10, :height => 10});
    var dc = bitmap.getDc();
    var time = RowFit.rowTime("10:07 " + WatchUi.loadResource(Rez.Strings.TimePM));
    var ok = true;
    for (var i = 0; i < 4; i++) {
        var y = WindowFrame.ROW_TOP + i * WindowFrame.ROW_PITCH;
        var text = RowFit.line(dc, Graphics.FONT_XTINY, time, "Espresso", "95mg", y);
        logger.debug(text);
        // The last row sits between the cut corners.
        if (text.find((i < 3) ? "Espresso" : "Espr") == null) { ok = false; }
    }
    return ok;
}
