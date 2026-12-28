import Toybox.WatchUi;
import Toybox.Graphics;
import Toybox.Application;
import Toybox.Time;

class DayDetailView extends WatchUi.View {

    // First drink shown; DayDetailDelegate scrolls it a page at a time.
    var firstRow;
    // Drinks on this day, as of the last onUpdate.
    var doseCount;

    // Layout, in percent of the screen; drawing and arrowAt share it.
    (:plain) private const LIST_TOP_PCT = 32;
    (:plain) private const LIST_BOTTOM_PCT = 88;
    (:plain) private const ROW_HEIGHT_PCT = 9;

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
        _tplDate = loadDateFormat();
        _sAm = WatchUi.loadResource(Rez.Strings.TimeAM);
        _sPm = WatchUi.loadResource(Rez.Strings.TimePM);
        _monthNames = MonthNames.load();
        var app = Application.getApp();
        _archived = (app.storageManager != null)
            ? app.storageManager.loadArchivedDosesForDay(ymd) : [];
    }

    (:plain)
    private function loadDateFormat() {
        return WatchUi.loadResource(Rez.Strings.DateLong);
    }

    (:window)
    private function loadDateFormat() {
        return WatchUi.loadResource(Rez.Strings.DateShort);
    }

    function onUpdate(dc) {
        var app = Application.getApp();
        var height = dc.getHeight();

        dc.setColor(Colors.BG, Colors.BG);
        dc.clear();

        if (app.caffeineModel == null || app.storageManager == null) { return; }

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
        var visible = visibleRows(height);
        if (firstRow > doseCount - visible) { firstRow = doseCount - visible; }
        if (firstRow < 0) { firstRow = 0; }

        // Resolve daily total from daily-totals store (covers days older than 14 days).
        var totalMg = 0;
        var totals = app.storageManager.loadDailyTotals();
        for (var i = 0; i < totals.size(); i++) {
            if (totals[i][0] == _ymd) {
                totalMg = totals[i][1];
                break;
            }
        }
        // For today, compute live total (it's not rolled up yet).
        var nowYmd = Util.ymdFromEpoch(Time.now().value());
        if (_ymd == nowYmd) {
            totalMg = app.caffeineModel.getDailyIntake(Time.now().value());
        }

        drawHeader(dc, app.caffeineModel, totalMg);

        if (dayDoses.size() == 0) {
            drawMessage(dc, (_ymd == nowYmd) ? _sNoDrinks : _sExpired);
            return;
        }

        for (var i = 0; firstRow + i < dayDoses.size() && i < visible; i++) {
            var dose = dayDoses[firstRow + i];
            var timeStr = Util.formatTime(dose[:time], _sAm, _sPm);
            var name = dose.hasKey(:name) && !dose[:name].equals("")
                ? dose[:name] : (Util.formatMg(dose[:mg]) + "mg");
            var mgStr = Util.formatMg(dose[:mg]) + "mg";
            var y = rowTop(height) + i * rowPitch(height);
            var line = RowFit.line(dc, Graphics.FONT_XTINY, timeStr, name, mgStr, y);

            dc.setColor(Colors.TEXT_PRIMARY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(dc.getWidth() / 2, y, Graphics.FONT_XTINY,
                line, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        drawArrows(dc, height, visible);
    }

    // There is no room above the first drink, so while the list is scrolled
    // the scroll-up arrow (drawArrows) takes the date's place.
    (:plain)
    private function drawHeader(dc, model, totalMg) {
        var width = dc.getWidth();
        var height = dc.getHeight();
        if (firstRow == 0) {
            dc.setColor(Colors.TEXT_SECONDARY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(width / 2, height * 12 / 100, Graphics.FONT_XTINY,
                Util.formatYmd(_ymd, _tplDate, _monthNames),
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        dc.setColor(Util.intakeColor(totalMg, Util.getDailyLimit()), Graphics.COLOR_TRANSPARENT);
        dc.drawText(width / 2, height * 22 / 100, Graphics.FONT_SMALL,
            Util.formatMg(totalMg) + " mg",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Instinct 2 / 2X: the date and the day's total beside the round window,
    // which keeps showing the level now.
    (:window)
    private function drawHeader(dc, model, totalMg) {
        WindowFrame.draw(dc, model.getCurrentLevel(Time.now().value()),
            Util.formatYmd(_ymd, _tplDate, _monthNames), WindowFrame.dayTotal(totalMg));
    }

    (:plain)
    private function drawMessage(dc, text) {
        dc.setColor(Colors.TEXT_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(dc.getWidth() / 2, dc.getHeight() * 55 / 100, Graphics.FONT_XTINY,
            text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    (:window)
    private function drawMessage(dc, text) {
        WindowFrame.drawMessage(dc, text);
    }

    (:plain)
    private function drawArrows(dc, height, visible) {
        if (firstRow > 0) {
            ListArrows.draw(dc, dc.getWidth() / 2, height * 12 / 100, height, true);
        }
        if (firstRow + visible < doseCount) {
            ListArrows.draw(dc, dc.getWidth() / 2, rowTop(height) + visible * rowPitch(height), height, false);
        }
    }

    (:window)
    private function drawArrows(dc, height, visible) {
        WindowFrame.drawArrows(dc, firstRow > 0, firstRow + visible < doseCount);
    }

    // -1 / 1 when a tap at y hits the scroll-up arrow (above the drinks, in the
    // date's place) or the scroll-down arrow (below them), each only while
    // drinks are hidden that way; 0 otherwise.
    function arrowAt(y, height) {
        var lineHeight = rowPitch(height);
        var top = rowTop(height) - lineHeight / 2; // rows are centred on their y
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

    // Center of the first row, distance between rows and rows shown; drawing,
    // arrowAt and scrolling share them.
    (:plain)
    private function rowTop(height) {
        return height * LIST_TOP_PCT / 100;
    }

    (:window)
    private function rowTop(height) {
        return WindowFrame.ROW_TOP;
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
        var lineHeight = rowPitch(height);
        var n = (lineHeight > 0) ? (height * (LIST_BOTTOM_PCT - LIST_TOP_PCT) / 100) / lineHeight : 1;
        return (n < 1) ? 1 : n;
    }

    (:window)
    private function visibleRows(height) {
        return 4;
    }
}
