import Toybox.WatchUi;
import Toybox.Graphics;
import Toybox.Application;
import Toybox.Time;

class DayDetailView extends WatchUi.View {

    // First drink shown; DayDetailDelegate scrolls it a page at a time.
    var firstRow;
    // Drinks on this day, as of the last onUpdate.
    var doseCount;

    // Layout, in thousandths of the screen height; drawing and arrowAt share it.
    // (:window) at 176 px: 4 rows of 18 px, the first centered on y 86.
    (:plain) private const LIST_TOP = 320;
    (:window) private const LIST_TOP = 489;
    (:plain) private const LIST_BOTTOM = 880;
    (:window) private const LIST_BOTTOM = 920;
    (:plain) private const ROW_HEIGHT = 90;
    (:window) private const ROW_HEIGHT = 103;

    // The date must fit beside the round window on (:window) watches.
    (:plain) private const DATE_FORMAT = Rez.Strings.DateLong;
    (:window) private const DATE_FORMAT = Rez.Strings.DateShort;

    private var _ymd;
    private var _sNoDrinks;
    private var _sExpired;
    private var _tplDate;
    private var _sAm;
    private var _sPm;
    // Doses of this day that were moved to the archive; read once.
    private var _archived;
    private var _monthNames;

    function initialize(ymd) {
        View.initialize();
        firstRow = 0;
        doseCount = 0;
        _ymd = ymd;
        _sNoDrinks = WatchUi.loadResource(Rez.Strings.NoDrinksToday);
        _sExpired = WatchUi.loadResource(Rez.Strings.DetailsExpired);
        _tplDate = WatchUi.loadResource(DATE_FORMAT);
        _sAm = WatchUi.loadResource(Rez.Strings.TimeAM);
        _sPm = WatchUi.loadResource(Rez.Strings.TimePM);
        _monthNames = MonthNames.load();
        var app = Application.getApp();
        _archived = (app.storageManager != null)
            ? app.storageManager.loadArchivedDosesForDay(ymd) : [];
    }

    (:plain)
    function onUpdate(dc) {
        var app = Application.getApp();
        var width = dc.getWidth();
        var height = dc.getHeight();

        dc.setColor(Colors.BG, Colors.BG);
        dc.clear();

        if (app.caffeineModel == null || app.storageManager == null) { return; }

        var visible = visibleRows(height);
        var dayDoses = loadDay(app, visible);

        // There is no room above the first drink, so while the list is
        // scrolled the scroll-up arrow takes the date's place.
        if (firstRow > 0) {
            ListArrows.draw(dc, width / 2, height * 12 / 100, height, true);
        } else {
            var headerStr = Util.formatYmd(_ymd, _tplDate, _monthNames);
            dc.setColor(Colors.TEXT_SECONDARY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(width / 2, height * 12 / 100, Graphics.FONT_XTINY,
                headerStr, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        var totalMg = dayTotal(app);
        var dailyLimit = Util.getDailyLimit();
        var mgColor = Util.intakeColor(totalMg, dailyLimit);

        dc.setColor(mgColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(width / 2, height * 22 / 100, Graphics.FONT_SMALL,
            Util.formatMg(totalMg) + " mg",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        if (dayDoses.size() == 0) {
            dc.setColor(Colors.TEXT_DIM, Graphics.COLOR_TRANSPARENT);
            var msg = isToday() ? _sNoDrinks : _sExpired;
            dc.drawText(width / 2, height * 55 / 100, Graphics.FONT_XTINY,
                msg, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        var listTop = height * LIST_TOP / 1000;
        var lineHeight = height * ROW_HEIGHT / 1000;

        for (var i = 0; firstRow + i < dayDoses.size() && i < visible; i++) {
            var dose = dayDoses[firstRow + i];
            var y = listTop + (i * lineHeight);
            var line = RowFit.doseLine(dc, dose, y, _sAm, _sPm);

            dc.setColor(Colors.TEXT_PRIMARY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(width / 2, y, Graphics.FONT_XTINY,
                line, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        if (firstRow + visible < doseCount) {
            ListArrows.draw(dc, width / 2, listTop + visible * lineHeight, height, false);
        }
    }

    // Instinct 2 / 2X: the date and the day's total beside the round window, which
    // keeps showing the level now; rows below.
    (:window)
    function onUpdate(dc) {
        var app = Application.getApp();
        if (app.caffeineModel == null || app.storageManager == null) {
            WindowFrame.draw(dc, 0.0, "", "");
            return;
        }
        var visible = visibleRows(dc.getHeight());
        var dayDoses = loadDay(app, visible);

        WindowFrame.draw(dc, app.caffeineModel.getCurrentLevel(Time.now().value()),
            Util.formatYmd(_ymd, _tplDate, _monthNames), WindowFrame.dayTotal(dayTotal(app)));
        if (doseCount == 0) {
            WindowFrame.drawMessage(dc, isToday() ? _sNoDrinks : _sExpired);
            return;
        }

        for (var i = 0; firstRow + i < doseCount && i < visible; i++) {
            var y = WindowFrame.ROW_TOP + i * WindowFrame.ROW_PITCH;
            WindowFrame.drawRow(dc, y,
                RowFit.doseLine(dc, dayDoses[firstRow + i], y, _sAm, _sPm), false);
        }
        WindowFrame.drawArrows(dc, firstRow > 0, firstRow + visible < doseCount);
    }

    private function isToday() {
        return _ymd == Util.ymdFromEpoch(Time.now().value());
    }

    // The day's drinks by time; also sets doseCount and keeps firstRow in range.
    private function loadDay(app, visible) {
        // Doses for this day: the archived ones (older), then those still in
        // the model. A day can straddle the boundary between the two.
        var dayDoses = [];
        for (var i = 0; i < _archived.size(); i++) { dayDoses.add(_archived[i]); }
        var live = app.storageManager.getDosesForDay(app.caffeineModel.getDoses(), _ymd);
        for (var i = 0; i < live.size(); i++) { dayDoses.add(live[i]); }
        // By time: an edited dose keeps its stored position. Insertion sort, a
        // day has few doses.
        for (var i = 1; i < dayDoses.size(); i++) {
            var d = dayDoses[i];
            var j = i - 1;
            while (j >= 0 && dayDoses[j][:time] > d[:time]) {
                dayDoses[j + 1] = dayDoses[j];
                j--;
            }
            dayDoses[j + 1] = d;
        }
        doseCount = dayDoses.size();
        if (firstRow > doseCount - visible) { firstRow = doseCount - visible; }
        if (firstRow < 0) { firstRow = 0; }
        return dayDoses;
    }

    private function dayTotal(app) {
        // Today is not rolled up yet: compute the live total.
        if (isToday()) { return app.caffeineModel.getDailyIntake(Time.now().value()); }
        // The daily-totals store covers days older than 14 days.
        return app.storageManager.getDailyTotal(_ymd);
    }

    // -1 / 1 when a tap at y hits the scroll-up arrow (above the drinks, in the
    // date's place) or the scroll-down arrow (below them), each only while
    // drinks are hidden that way; 0 otherwise.
    function arrowAt(y, height) {
        var lineHeight = height * ROW_HEIGHT / 1000;
        var top = height * LIST_TOP / 1000 - lineHeight / 2; // rows are centred on their y
        var visible = visibleRows(height);
        if (y < top) { return (firstRow > 0) ? -1 : 0; }
        if (y >= top + visible * lineHeight) { return (firstRow + visible < doseCount) ? 1 : 0; }
        return 0;
    }

    // Scroll a page of drinks (direction -1 up, 1 down).
    function scrollPage(direction, height) {
        var visible = visibleRows(height);
        var start = firstRow + direction * visible;
        if (start > doseCount - visible) { start = doseCount - visible; }
        if (start < 0) { start = 0; }
        firstRow = start;
        WatchUi.requestUpdate();
    }

    private function visibleRows(height) {
        var lineHeight = height * ROW_HEIGHT / 1000;
        var n = (lineHeight > 0) ? (height * (LIST_BOTTOM - LIST_TOP) / 1000) / lineHeight : 1;
        return (n < 1) ? 1 : n;
    }
}
