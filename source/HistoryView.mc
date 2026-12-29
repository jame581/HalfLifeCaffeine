import Toybox.WatchUi;
import Toybox.Graphics;
import Toybox.Application;
import Toybox.Time;

class HistoryView extends WatchUi.View {

    // Selected index into the day list (0 = most recent). Updated by HistoryDelegate.
    var selectedIndex;

    // Completed days and today as one list, 3 numbers a day (see
    // StorageManager.loadDailyTotals), today last. Day 0 is today: ymdAt, mgAt.
    // 90 days as rows of their own left too little memory to open a day on 64 KB watches.
    // Built in onUpdate from dailyTotals + today's live dose sum.
    var days;

    // Layout, in percent of the screen (the list: thousandths); drawing and
    // indexAt share it. (:window) at 176 px: 2 rows of 18 px from y 118.
    private const CHART_TOP_PCT = 15;
    private const CHART_BOTTOM_PCT = 48;
    private const CHART_INSET_PCT = 12;
    private const MAX_BARS = 14;
    (:plain) private const LIST_TOP = 540;
    (:window) private const LIST_TOP = 671;
    (:plain) private const LIST_BOTTOM = 840; // three rows, then the scroll-down arrow
    (:window) private const LIST_BOTTOM = 900;
    (:plain) private const ROW_HEIGHT = 100;
    (:window) private const ROW_HEIGHT = 103;

    private var _sTitle;
    private var _sEmpty;
    private var _tplDateShort;
    private var _monthNames;

    function initialize() {
        View.initialize();
        selectedIndex = 0;
        days = [];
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
        days = null; // the last redraw's copy and a new one may not both fit
        days = app.storageManager.loadDailyTotals();
        days.addAll([Util.ymdFromEpoch(now), app.caffeineModel.getDailyIntake(now), 0]);

        var dailyLimit = Util.getDailyLimit();

        drawTitle(dc, width, height);
        drawBarChart(dc, width, height, dailyLimit);
        drawDayList(dc, width, height, dailyLimit);
    }

    private function dayCount() { return days.size() / 3; }
    private function ymdAt(day) { return days[days.size() - 3 - 3 * day]; }
    private function mgAt(day) { return days[days.size() - 2 - 3 * day]; }

    (:plain)
    private function drawTitle(dc, width, height) {
        dc.setColor(Colors.TEXT_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(width / 2, height * 8 / 100, Graphics.FONT_XTINY,
            _sTitle, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Top ~37% of screen height: 14-bar chart with daily-limit reference line.
    // Screen layout: title 0-15%, chart 15-50%, day list 50-95%.
    (:plain)
    private function drawBarChart(dc, width, height, dailyLimit) {
        var chartTop = height * CHART_TOP_PCT / 100;
        var chartBottom = height * CHART_BOTTOM_PCT / 100;
        var chartHeight = chartBottom - chartTop;
        var chartLeftInset = width * CHART_INSET_PCT / 100;
        var chartWidth = width - 2 * chartLeftInset;

        if (dayCount() == 0) { return; }

        // Always reserve 14 slots so bar width stays consistent regardless of
        // history length. Slots are filled right-to-left (newest on the right);
        // unfilled slots render as empty space.
        var maxBars = MAX_BARS;
        var filledCount = dayCount() < maxBars ? dayCount() : maxBars;

        // Compute scale from the filled rows only.
        var maxVal = dailyLimit * 110 / 100;
        for (var i = 0; i < filledCount; i++) {
            var v = mgAt(i) * 110 / 100;
            if (v > maxVal) { maxVal = v; }
        }
        if (maxVal <= 0) { maxVal = 1; }

        var barSlotWidth = chartWidth / maxBars;
        var barInnerWidth = barSlotWidth * 70 / 100;
        var barGap = (barSlotWidth - barInnerWidth) / 2;

        // Draw filled bars anchored to the right.
        // Slot index runs 0..maxBars-1 left to right. Newest day fills the rightmost slot.
        for (var i = 0; i < filledCount; i++) {
            var total = mgAt(i); // day 0 = today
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

    // Instinct 2 / 2X: the title beside the round window with the level now.
    (:window)
    private function drawTitle(dc, width, height) {
        WindowFrame.draw(dc,
            Application.getApp().caffeineModel.getCurrentLevel(Time.now().value()), _sTitle, "");
    }

    // 14 slots of 10 px between the ring and the day list. Bars and limit line
    // are both white, so the line is black where it crosses a bar.
    (:window)
    private function drawBarChart(dc, width, height, dailyLimit) {
        var bottom = 114;
        var chartHeight = bottom - WindowFrame.CONTENT_TOP;
        var count = (dayCount() < MAX_BARS) ? dayCount() : MAX_BARS;
        var maxVal = dailyLimit;
        for (var i = 0; i < count; i++) {
            if (mgAt(i) > maxVal) { maxVal = mgAt(i); }
        }
        maxVal = maxVal * 110 / 100;
        if (maxVal <= 0) { maxVal = 1; }
        var limitY = bottom - dailyLimit * chartHeight / maxVal;

        dc.setColor(Colors.TEXT_PRIMARY, Graphics.COLOR_TRANSPARENT);
        for (var x = 18; x < 158; x += 8) {
            dc.drawLine(x, limitY, x + 4, limitY);
        }
        for (var i = 0; i < count; i++) {
            var barHeight = mgAt(i) * chartHeight / maxVal;
            if (barHeight < 1 && mgAt(i) > 0) { barHeight = 1; }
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

    (:window)
    private function drawDayList(dc, width, height, dailyLimit) {
        var visible = visibleRows(height);
        var first = scrollStart(height);
        for (var i = 0; i < visible && first + i < dayCount(); i++) {
            var y = 127 + i * WindowFrame.ROW_PITCH;
            var date = Util.formatYmd(ymdAt(first + i), _tplDateShort, _monthNames);
            WindowFrame.selectRow(dc, y, first + i == selectedIndex);
            dc.drawText(WindowFrame.DAY_LEFT, y, Graphics.FONT_XTINY, date,
                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.drawText(WindowFrame.DAY_RIGHT, y, Graphics.FONT_XTINY,
                WindowFrame.totalBeside(dc, date, mgAt(first + i)),
                Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        WindowFrame.drawArrows(dc, first > 0, first + visible < dayCount());
    }

    // Bottom region of screen: scrollable list of days, selected row highlighted.
    (:plain)
    private function drawDayList(dc, width, height, dailyLimit) {
        var listTop = height * LIST_TOP / 1000;
        var listBottom = height * LIST_BOTTOM / 1000;
        var rowHeight = height * ROW_HEIGHT / 1000;
        var visibleCount = visibleRows(height);

        if (dayCount() == 0) {
            dc.setColor(Colors.TEXT_DIM, Graphics.COLOR_TRANSPARENT);
            dc.drawText(width / 2, (listTop + listBottom) / 2, Graphics.FONT_XTINY,
                _sEmpty, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        var first = scrollStart(height);

        var listLeftInset = width * 10 / 100;
        var listRightInset = width * 10 / 100;
        var listWidth = width - listLeftInset - listRightInset;

        for (var i = 0; i < visibleCount && (first + i) < dayCount(); i++) {
            var rowIdx = first + i;
            var rowY = listTop + (i * rowHeight);
            var isSelected = (rowIdx == selectedIndex);

            if (isSelected) {
                dc.setColor(Colors.TRACK, Colors.BG);
                dc.fillRectangle(listLeftInset, rowY, listWidth, rowHeight - 2);
            }

            var dateStr = Util.formatYmd(ymdAt(rowIdx), _tplDateShort, _monthNames);
            var mg = mgAt(rowIdx);
            var mgStr = Util.formatMg(mg) + " mg";

            // Color the mg text by proportion of daily limit.
            var mgColor = Util.intakeColor(mg, dailyLimit);

            dc.setColor(Colors.TEXT_PRIMARY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(listLeftInset + 6, rowY + rowHeight / 2,
                Graphics.FONT_XTINY, dateStr,
                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

            dc.setColor(mgColor, Graphics.COLOR_TRANSPARENT);
            dc.drawText(listLeftInset + listWidth - 6, rowY + rowHeight / 2,
                Graphics.FONT_XTINY, mgStr,
                Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        if (first > 0) {
            ListArrows.draw(dc, width / 2, (height * CHART_BOTTOM_PCT / 100 + listTop) / 2, height, true);
        }
        if (first + visibleCount < dayCount()) {
            ListArrows.draw(dc, width / 2, listTop + visibleCount * rowHeight + rowHeight * 4 / 10, height, false);
        }
    }

    // Row index (0 is today) under a tap at x, y on a width x height screen,
    // from a list row or a chart bar; -1 when the tap hits neither.
    function indexAt(x, y, width, height) {
        var count = dayCount();
        if (count == 0) { return -1; }

        var listTop = height * LIST_TOP / 1000;
        var rowHeight = height * ROW_HEIGHT / 1000;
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
        var listTop = height * LIST_TOP / 1000;
        var visible = visibleRows(height);
        var first = scrollStart(height);
        if (y > height * CHART_BOTTOM_PCT / 100 && y < listTop) {
            return (first > 0) ? -1 : 0;
        }
        if (y >= listTop + visible * (height * ROW_HEIGHT / 1000)) {
            return (first + visible < dayCount()) ? 1 : 0;
        }
        return 0;
    }

    // Scroll a page (direction -1 up, 1 down) and leave the cursor on the
    // last row shown, so the list window follows it.
    function scrollPage(direction, height) {
        var visible = visibleRows(height);
        var count = dayCount();
        var start = scrollStart(height) + direction * visible;
        if (start > count - visible) { start = count - visible; }
        if (start < 0) { start = 0; }
        var sel = start + visible - 1;
        if (sel > count - 1) { sel = count - 1; }
        if (sel < 0) { sel = 0; }
        selectedIndex = sel;
        WatchUi.requestUpdate();
    }

    private function visibleRows(height) {
        var rowHeight = height * ROW_HEIGHT / 1000;
        var n = (rowHeight > 0) ? (height * (LIST_BOTTOM - LIST_TOP) / 1000) / rowHeight : 1;
        return (n < 1) ? 1 : n;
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
        if (newIndex >= dayCount()) { newIndex = dayCount() - 1; }
        if (newIndex != selectedIndex) {
            selectedIndex = newIndex;
            WatchUi.requestUpdate();
        }
    }

    // Called by HistoryDelegate on SELECT to get the currently-highlighted day.
    // Returns the ymd int, or -1 if no rows.
    function getSelectedYmd() {
        if (dayCount() == 0) { return -1; }
        if (selectedIndex >= dayCount()) { return -1; }
        return ymdAt(selectedIndex);
    }
}
