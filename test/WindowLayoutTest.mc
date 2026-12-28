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
