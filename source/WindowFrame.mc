import Toybox.Graphics;

// What every full screen shares on Instinct 2 / 2X: the caffeine level in the
// round window (62x62 at the top right), two short lines left of it, and rows
// below. The ring around the window hides everything right of x 100 down to
// y 75, and the screen's bottom corners are cut off from y 135 down.
(:window)
module WindowFrame {

    const CONTENT_TOP = 76;
    const ROW_TOP = 86;    // center of the first list row
    const ROW_PITCH = 18;

    const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

    // Four digits fill the window, so "mg" is left out from 1000 mg up.
    function showsUnit(level) {
        return (level + 0.5).toNumber() < 1000;
    }

    // Clears the screen and draws the window and the two lines beside it.
    function draw(dc, level, line1, line2) {
        dc.setColor(Colors.BG, Colors.BG);
        dc.clear();
        dc.setColor(Colors.TEXT_PRIMARY, Graphics.COLOR_TRANSPARENT);
        if (showsUnit(level)) {
            dc.drawText(144, 25, Graphics.FONT_NUMBER_MILD, Util.formatMg(level), CENTER);
            dc.drawText(144, 47, Graphics.FONT_XTINY, "mg", CENTER);
        } else {
            dc.drawText(144, 31, Graphics.FONT_NUMBER_MILD, Util.formatMg(level), CENTER);
        }
        dc.drawText(60, 33, Graphics.FONT_XTINY, line1, CENTER);
        dc.drawText(56, 52, Graphics.FONT_XTINY, line2, CENTER);
    }

    // Bar behind the row centered on y; leaves the color set for the row's text.
    function selectRow(dc, y, selected) {
        dc.setColor(Colors.TEXT_PRIMARY, Graphics.COLOR_TRANSPARENT);
        if (selected) {
            dc.fillRectangle(0, y - 7, dc.getWidth(), ROW_PITCH);
            dc.setColor(Colors.BG, Graphics.COLOR_TRANSPARENT);
        }
    }

    function drawRow(dc, y, text, selected) {
        selectRow(dc, y, selected);
        dc.drawText(dc.getWidth() / 2, y, Graphics.FONT_XTINY, text, CENTER);
    }

    // A day's intake with its limit mark: "430 mg !!".
    function dayTotal(mg) {
        return Util.formatMg(mg) + " mg" + NarrowText.limitMark(mg, Util.getDailyLimit());
    }

    // Left and right edge of the two-column rows; the lower one ends at y 152.
    const DAY_LEFT = 20;
    const DAY_RIGHT = 156;

    // A day's intake for a row that starts with date. Without its limit mark
    // when the two would come closer than 5 px ("28. März" and "1000 mg !!").
    function totalBeside(dc, date, mg) {
        var text = dayTotal(mg);
        var used = dc.getTextWidthInPixels(date, Graphics.FONT_XTINY)
            + dc.getTextWidthInPixels(text, Graphics.FONT_XTINY);
        return (used + 5 > DAY_RIGHT - DAY_LEFT) ? Util.formatMg(mg) + " mg" : text;
    }

    // One or two centered lines in the empty space of a list.
    function drawMessage(dc, text) {
        var lines = NarrowText.wrapOn(dc, Graphics.FONT_XTINY, text, 160, 160);
        for (var i = 0; i < lines.size(); i++) {
            drawRow(dc, 110 + (2 * i - lines.size() + 1) * 10, lines[i], false);
        }
    }

    // The title stays while a list is scrolled: ▲ fits below it.
    function drawArrows(dc, up, down) {
        if (up) { ListArrows.draw(dc, 56, 68, dc.getHeight(), true); }
        if (down) { ListArrows.draw(dc, 88, 163, dc.getHeight(), false); }
    }

    // Width a centered line at y can use; halfLine is half its height.
    function rowWidth(y, halfLine) {
        var bottom = y + halfLine;
        if (bottom <= 135) { return 168; }
        var width = 176 - 2 * (bottom - 135 + 2);
        if (width > 168) { return 168; }
        return (width > 0) ? width : 0;
    }
}
