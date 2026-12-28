import Toybox.WatchUi;
import Toybox.Graphics;
import Toybox.Application;
import Toybox.Time;

class HistoryView extends WatchUi.View {

    // Selected index into the day list (0 = most recent). Updated by HistoryDelegate.
    var selectedIndex;

    // Cached combined list of day rows, [ymd, totalMg], newest-first.
    // Built in onUpdate from dailyTotals + today's live dose sum.
    var dayRows;

    // Layout, in percent of the screen; drawing and indexAt share it.
    private const CHART_TOP_PCT = 15;
    private const CHART_BOTTOM_PCT = 48;
    private const CHART_INSET_PCT = 12;
    private const MAX_BARS = 14;
    (:plain) private const LIST_TOP_PCT = 54;
    (:plain) private const LIST_BOTTOM_PCT = 84; // three rows, then the scroll-down arrow
    (:plain) private const ROW_HEIGHT_PCT = 10;

    private var _sTitle;
    private var _sEmpty;
    private var _tplDateShort;
    private var _monthNames;

    function initialize() {
        View.initialize();
        selectedIndex = 0;
        dayRows = [];
        _sTitle = WatchUi.loadResource(Rez.Strings.TitleHistory);
        _sEmpty = WatchUi.loadResource(Rez.Strings.NoHistoryYet);
        _tplDateShort = WatchUi.loadResource(Rez.Strings.DateShort);
        _monthNames = MonthNames.load();
    }

    function onUpdate(dc) {
        var app = Application.getApp();
        var width = dc.getWidth();
        var height = dc.getHeight();

        dc.setColor(Colors.BG, Colors.BG);
        dc.clear();

        if (app.caffeineModel == null || app.storageManager == null) {
            dc.setColor(Colors.TEXT_DIM, Graphics.COLOR_TRANSPARENT);
            dc.drawText(width / 2, height / 2, Graphics.FONT_SMALL,
                _sTitle, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        var now = Time.now().value();
        dayRows = buildDayRows(app, now);

        var dailyLimit = Util.getDailyLimit();

        drawTitle(dc, app, now);
        drawBarChart(dc, width, height, dayRows, dailyLimit);
        drawDayList(dc, width, height, dayRows, dailyLimit);
    }

    // Build newest-first list of [ymd, totalMg] rows.
    // Today's entry is computed from live doses; earlier days come from dailyTotals.
    private function buildDayRows(app, now) {
        var rows = [];
        var todayYmd = Util.ymdFromEpoch(now);
        var todayMg = app.caffeineModel.getDailyIntake(now);
        rows.add([todayYmd, todayMg]);

        var totals = app.storageManager.loadDailyTotals();
        // totals are oldest-first; iterate in reverse to prepend newest-first to rows.
        for (var i = totals.size() - 1; i >= 0; i--) {
            rows.add([totals[i][0], totals[i][1]]);
        }
        return rows;
    }

    (:plain)
    private function drawTitle(dc, app, now) {
        dc.setColor(Colors.TEXT_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(dc.getWidth() / 2, dc.getHeight() * 8 / 100, Graphics.FONT_XTINY,
            _sTitle, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Instinct 2 / 2X: the title beside the round window with the level now.
    (:window)
    private function drawTitle(dc, app, now) {
        WindowFrame.draw(dc, app.caffeineModel.getCurrentLevel(now), _sTitle, "");
    }

    // Value at the top of the chart: 10 % above the limit and every bar.
    private function chartMax(rows, count, dailyLimit) {
        var maxVal = dailyLimit * 110 / 100;
        for (var i = 0; i < count; i++) {
            var v = rows[i][1] * 110 / 100;
            if (v > maxVal) { maxVal = v; }
        }
        return (maxVal > 0) ? maxVal : 1;
    }

    // 14 slots of 10 px between the ring and the day list. Bars and limit line
    // are both white, so the line is black where it crosses a bar.
    (:window)
    private function drawBarChart(dc, width, height, rows, dailyLimit) {
        var bottom = 114;
        var chartHeight = bottom - WindowFrame.CONTENT_TOP;
        var count = (rows.size() < MAX_BARS) ? rows.size() : MAX_BARS;
        var maxVal = chartMax(rows, count, dailyLimit);
        var limitY = bottom - dailyLimit * chartHeight / maxVal;

        dc.setColor(Colors.TEXT_PRIMARY, Graphics.COLOR_TRANSPARENT);
        for (var x = 18; x < 158; x += 8) {
            dc.drawLine(x, limitY, x + 4, limitY);
        }
        for (var i = 0; i < count; i++) {
            var barHeight = rows[i][1] * chartHeight / maxVal;
            if (barHeight < 1 && rows[i][1] > 0) { barHeight = 1; }
            var x = 19 + (MAX_BARS - 1 - i) * 10; // newest on the right
            var y = bottom - barHeight;
            dc.setColor(Colors.TEXT_PRIMARY, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x, y, 7, barHeight);
            if (y < limitY) {
                dc.setColor(Colors.BG, Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(x, limitY, 7, 1);
            }
        }
    }

    // Top ~37% of screen height: 14-bar chart with daily-limit reference line.
    // Screen layout: title 0-15%, chart 15-50%, day list 50-95%.
    (:plain)
    private function drawBarChart(dc, width, height, rows, dailyLimit) {
        var chartTop = height * CHART_TOP_PCT / 100;
        var chartBottom = height * CHART_BOTTOM_PCT / 100;
        var chartHeight = chartBottom - chartTop;
        var chartLeftInset = width * CHART_INSET_PCT / 100;
        var chartWidth = width - 2 * chartLeftInset;

        if (rows.size() == 0) { return; }

        // Always reserve 14 slots so bar width stays consistent regardless of
        // history length. Slots are filled right-to-left (newest on the right);
        // unfilled slots render as empty space.
        var maxBars = MAX_BARS;
        var filledCount = rows.size() < maxBars ? rows.size() : maxBars;

        // Compute scale from the filled rows only.
        var maxVal = chartMax(rows, filledCount, dailyLimit);

        var barSlotWidth = chartWidth / maxBars;
        var barInnerWidth = barSlotWidth * 70 / 100;
        var barGap = (barSlotWidth - barInnerWidth) / 2;

        // Draw filled bars anchored to the right.
        // Slot index runs 0..maxBars-1 left to right. Newest day fills the rightmost slot.
        for (var i = 0; i < filledCount; i++) {
            var row = rows[i]; // rows[0] = today (newest)
            var total = row[1];
            var barPixelHeight = (total * chartHeight) / maxVal;
            if (barPixelHeight < 1 && total > 0) { barPixelHeight = 1; }
            var slotIdx = maxBars - 1 - i; // newest goes rightmost
            var bx = chartLeftInset + (slotIdx * barSlotWidth) + barGap;
            var by = chartBottom - barPixelHeight;

            var color = Util.intakeColor(total, dailyLimit);

            dc.setColor(color, Colors.BG);
            dc.fillRectangle(bx, by, barInnerWidth, barPixelHeight);
        }

        // Daily-limit reference line (dashed-ish — we draw short segments).
        var limitY = chartBottom - ((dailyLimit * chartHeight) / maxVal);
        if (limitY > chartTop && limitY < chartBottom) {
            dc.setColor(Colors.DANGER, Colors.BG);
            var dashLen = 4;
            var gapLen = 4;
            var x = chartLeftInset;
            while (x < chartLeftInset + chartWidth) {
                var endX = x + dashLen;
                if (endX > chartLeftInset + chartWidth) { endX = chartLeftInset + chartWidth; }
                dc.drawLine(x, limitY, endX, limitY);
                x = endX + gapLen;
            }
        }
    }

    // Bottom region of screen: scrollable list of days, selected row highlighted.
    private function drawDayList(dc, width, height, rows, dailyLimit) {
        var visibleCount = visibleRows(height);

        if (rows.size() == 0) {
            drawEmpty(dc);
            return;
        }

        var first = scrollStart(height);

        for (var i = 0; i < visibleCount && (first + i) < rows.size(); i++) {
            var row = rows[first + i];
            drawDayRow(dc, rowTop(height) + i * rowPitch(height),
                Util.formatYmd(row[0], _tplDateShort, _monthNames),
                row[1], dailyLimit, first + i == selectedIndex);
        }

        drawArrows(dc, height, first > 0, first + visibleCount < rows.size());
    }

    (:plain)
    private function drawEmpty(dc) {
        dc.setColor(Colors.TEXT_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(dc.getWidth() / 2, dc.getHeight() * (LIST_TOP_PCT + LIST_BOTTOM_PCT) / 200,
            Graphics.FONT_XTINY, _sEmpty,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    (:window)
    private function drawEmpty(dc) {
        WindowFrame.drawMessage(dc, _sEmpty);
    }

    // rowY is the row's top edge.
    (:plain)
    private function drawDayRow(dc, rowY, dateStr, mg, dailyLimit, isSelected) {
        var width = dc.getWidth();
        var rowHeight = rowPitch(dc.getHeight());
        var inset = width * 10 / 100;

        if (isSelected) {
            dc.setColor(Colors.TRACK, Colors.BG);
            dc.fillRectangle(inset, rowY, width - 2 * inset, rowHeight - 2);
        }

        dc.setColor(Colors.TEXT_PRIMARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(inset + 6, rowY + rowHeight / 2,
            Graphics.FONT_XTINY, dateStr,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        // Color the mg text by proportion of daily limit.
        dc.setColor(Util.intakeColor(mg, dailyLimit), Graphics.COLOR_TRANSPARENT);
        dc.drawText(width - inset - 6, rowY + rowHeight / 2,
            Graphics.FONT_XTINY, Util.formatMg(mg) + " mg",
            Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    (:window)
    private function drawDayRow(dc, rowY, dateStr, mg, dailyLimit, isSelected) {
        var y = rowY + WindowFrame.ROW_PITCH / 2;
        WindowFrame.selectRow(dc, y, isSelected);
        dc.drawText(24, y, Graphics.FONT_XTINY, dateStr,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(152, y, Graphics.FONT_XTINY, WindowFrame.dayTotal(mg),
            Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    (:plain)
    private function drawArrows(dc, height, up, down) {
        var cx = dc.getWidth() / 2;
        var listTop = rowTop(height);
        var rowHeight = rowPitch(height);
        if (up) {
            ListArrows.draw(dc, cx, (height * CHART_BOTTOM_PCT / 100 + listTop) / 2, height, true);
        }
        if (down) {
            ListArrows.draw(dc, cx, listTop + visibleRows(height) * rowHeight + rowHeight * 4 / 10, height, false);
        }
    }

    (:window)
    private function drawArrows(dc, height, up, down) {
        WindowFrame.drawArrows(dc, up, down);
    }

    // Row index (into dayRows) under a tap at x, y on a width x height screen,
    // from a list row or a chart bar; -1 when the tap hits neither.
    function indexAt(x, y, width, height) {
        var count = dayRows.size();
        if (count == 0) { return -1; }

        var listTop = rowTop(height);
        var rowHeight = rowPitch(height);
        var visibleCount = visibleRows(height);
        if (y >= listTop && rowHeight > 0) {
            var slot = (y - listTop) / rowHeight;
            var idx = scrollStart(height) + slot;
            return (slot < visibleCount && idx < count) ? idx : -1;
        }

        var chartLeft = width * CHART_INSET_PCT / 100;
        var slotWidth = (width - 2 * chartLeft) / MAX_BARS;
        if (y < height * CHART_TOP_PCT / 100 || y > height * CHART_BOTTOM_PCT / 100
                || x < chartLeft || slotWidth <= 0) {
            return -1;
        }
        var barSlot = (x - chartLeft) / slotWidth;
        var dayIdx = MAX_BARS - 1 - barSlot; // newest on the right
        return (barSlot < MAX_BARS && dayIdx < count) ? dayIdx : -1;
    }

    // -1 / 1 when a tap at x, y hits the scroll-up arrow (between the chart and
    // the list) or the scroll-down arrow (below the list), each only while rows
    // are hidden that way; 0 otherwise.
    function arrowAt(x, y, width, height) {
        var listTop = rowTop(height);
        var visible = visibleRows(height);
        var first = scrollStart(height);
        if (y > height * CHART_BOTTOM_PCT / 100 && y < listTop) {
            return (first > 0) ? -1 : 0;
        }
        if (y >= listTop + visible * rowPitch(height)) {
            return (first + visible < dayRows.size()) ? 1 : 0;
        }
        return 0;
    }

    // Scroll a page (direction -1 up, 1 down) and leave the cursor on the
    // last row shown, so the list window follows it.
    function scrollPage(direction, height) {
        var visible = visibleRows(height);
        var count = dayRows.size();
        var start = scrollStart(height) + direction * visible;
        if (start > count - visible) { start = count - visible; }
        if (start < 0) { start = 0; }
        var sel = start + visible - 1;
        if (sel > count - 1) { sel = count - 1; }
        if (sel < 0) { sel = 0; }
        selectedIndex = sel;
        WatchUi.requestUpdate();
    }

    // Top edge of the first row, distance between rows and rows shown; drawing,
    // indexAt, arrowAt and scrolling share them.
    (:plain)
    private function rowTop(height) {
        return height * LIST_TOP_PCT / 100;
    }

    (:window)
    private function rowTop(height) {
        return 118;
    }

    (:plain)
    private function rowPitch(height) {
        return height * ROW_HEIGHT_PCT / 100;
    }

    (:window)
    private function rowPitch(height) {
        return WindowFrame.ROW_PITCH;
    }

    (:plain)
    private function visibleRows(height) {
        var rowHeight = rowPitch(height);
        var n = (rowHeight > 0) ? (height * (LIST_BOTTOM_PCT - LIST_TOP_PCT) / 100) / rowHeight : 1;
        return (n < 1) ? 1 : n;
    }

    (:window)
    private function visibleRows(height) {
        return 2;
    }

    // First row shown, so that selectedIndex is visible.
    function scrollStart(height) {
        var visibleCount = visibleRows(height);
        return (selectedIndex >= visibleCount) ? selectedIndex - visibleCount + 1 : 0;
    }

    // Called by HistoryDelegate on UP/DOWN input.
    function moveSelection(delta) {
        var newIndex = selectedIndex + delta;
        if (newIndex < 0) { newIndex = 0; }
        if (newIndex >= dayRows.size()) { newIndex = dayRows.size() - 1; }
        if (newIndex != selectedIndex) {
            selectedIndex = newIndex;
            WatchUi.requestUpdate();
        }
    }

    // Called by HistoryDelegate on SELECT to get the currently-highlighted day.
    // Returns the ymd int, or -1 if no rows.
    function getSelectedYmd() {
        if (dayRows.size() == 0) { return -1; }
        if (selectedIndex >= dayRows.size()) { return -1; }
        return dayRows[selectedIndex][0];
    }
}
