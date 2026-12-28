import Toybox.WatchUi;
import Toybox.Graphics;
import Toybox.Application;
import Toybox.Time;
import Toybox.Lang;

class SummaryView extends WatchUi.View {

    (:plain) private var _sUnit;
    private var _sClear;
    private var _tplSleepSafe;
    private var _tplSleepSafeAt;
    private var _tplSleepSafeTomorrow;
    private var _sAm;
    private var _sPm;
    private var _tplIntake;
    (:plain) private var _sHint;
    (:window) private var _sNow;
    (:window) private var _sCaffeine;
    private var _unitHour;
    private var _unitMinute;

    function initialize() {
        View.initialize();
        _sClear = WatchUi.loadResource(Rez.Strings.Clear);
        _tplSleepSafe = WatchUi.loadResource(Rez.Strings.SummarySleepSafeIn);
        _tplSleepSafeAt = WatchUi.loadResource(Rez.Strings.SummarySleepSafeAt);
        _tplSleepSafeTomorrow = WatchUi.loadResource(Rez.Strings.SummarySleepSafeTomorrow);
        _sAm = WatchUi.loadResource(Rez.Strings.TimeAM);
        _sPm = WatchUi.loadResource(Rez.Strings.TimePM);
        _tplIntake = WatchUi.loadResource(Rez.Strings.SummaryIntake);
        _unitHour = WatchUi.loadResource(Rez.Strings.UnitHour);
        _unitMinute = WatchUi.loadResource(Rez.Strings.UnitMinute);
        loadLabels();
    }

    (:plain)
    private function loadLabels() {
        _sUnit = WatchUi.loadResource(Rez.Strings.SummaryUnit);
        _sHint = WatchUi.loadResource(Rez.Strings.SummaryHint);
    }

    (:window)
    private function loadLabels() {
        _sNow = WatchUi.loadResource(Rez.Strings.TimelineNow);
        _sCaffeine = WatchUi.loadResource(Rez.Strings.NarrowCaffeine);
    }

    function onUpdate(dc) {
        var app = Application.getApp();
        var now = Time.now().value();
        var level = 0.0;
        var dailyIntake = 0;
        var minutesToSafe = 0;
        var dailyLimit = Util.getDailyLimit();

        if (app.caffeineModel != null) {
            level = app.caffeineModel.getCurrentLevel(now);
            dailyIntake = app.caffeineModel.getDailyIntake(now);
            minutesToSafe = app.caffeineModel.getMinutesToSafe(now, Util.getSleepSafeMg());
        }

        // Time until sleep-safe
        var sleepText = _sClear;
        var kind = Util.safeSleepKind(level, minutesToSafe);
        if (kind == 2) {
            sleepText = Lang.format(_tplSleepSafe,
                [Util.formatDuration(minutesToSafe, _unitHour, _unitMinute) + "+"]);
        } else if (kind == 1 && Util.getSleepTimeFormat() == 0) {
            var safeAt = now + minutesToSafe * 60;
            sleepText = Lang.format(Util.isNextLocalDay(now, safeAt) ? _tplSleepSafeTomorrow : _tplSleepSafeAt,
                [Util.formatTime(safeAt, _sAm, _sPm)]);
        } else if (kind == 1) {
            sleepText = Lang.format(_tplSleepSafe,
                [Util.formatDuration(minutesToSafe, _unitHour, _unitMinute)]);
        }

        drawScreen(dc, level, dailyIntake, dailyLimit, sleepText);
    }

    (:plain)
    private function drawScreen(dc, level, dailyIntake, dailyLimit, sleepText) {
        var app = Application.getApp();
        var width = dc.getWidth();
        var height = dc.getHeight();

        dc.setColor(Colors.BG, Colors.BG);
        dc.clear();

        var alertStatus = "ok";
        if (app.alertManager != null) {
            alertStatus = app.alertManager.getStatus(dailyIntake, dailyLimit);
        }

        var centerX = width / 2;

        // Current caffeine level (large, centered)
        dc.setColor(Colors.TEXT_PRIMARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(centerX, (height * 18 / 100), Graphics.FONT_NUMBER_HOT,
            Util.formatMg(level), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(Colors.TEXT_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(centerX, (height * 33 / 100), Graphics.FONT_TINY,
            _sUnit, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Progress bar
        var barY = height * 42 / 100;
        var barWidth = width * 60 / 100;
        var barHeight = 8;
        var barX = centerX - barWidth / 2;
        dc.setColor(Colors.TRACK, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(barX, barY, barWidth, barHeight);
        var fillRatio = dailyIntake.toFloat() / dailyLimit.toFloat();
        if (fillRatio > 1.0) { fillRatio = 1.0; }
        var fillWidth = (barWidth * fillRatio).toNumber();
        var barColor = Colors.ACCENT;
        if (alertStatus.equals("warning")) { barColor = Colors.WARNING; }
        if (alertStatus.equals("over")) { barColor = Colors.DANGER; }
        dc.setColor(barColor, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(barX, barY, fillWidth, barHeight);

        // Long durations and long translations overflow FONT_SMALL; step down until it fits.
        var sleepFont = fitFont(dc, sleepText,
            [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY], width * 92 / 100);
        dc.setColor(Colors.TEXT_PRIMARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(centerX, (height * 55 / 100), sleepFont,
            sleepText, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Daily intake vs limit
        var intakeText = Lang.format(_tplIntake, [dailyIntake.toString(), dailyLimit.toString()]);
        var intakeColor = Colors.TEXT_SECONDARY;
        if (alertStatus.equals("warning")) { intakeColor = Colors.WARNING; }
        if (alertStatus.equals("over")) { intakeColor = Colors.DANGER; }
        dc.setColor(intakeColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(centerX, (height * 70 / 100), Graphics.FONT_TINY,
            intakeText, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Hint
        dc.setColor(Colors.TEXT_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(centerX, (height * 88 / 100), Graphics.FONT_XTINY,
            _sHint, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Instinct 2 / 2X. No hint: it does not fit between the cut corners.
    (:window)
    private function drawScreen(dc, level, dailyIntake, dailyLimit, sleepText) {
        WindowFrame.draw(dc, level, _sCaffeine, _sNow);
        var centerX = dc.getWidth() / 2;

        dc.drawRectangle(12, 79, 152, 9);
        var fill = 152 * dailyIntake / dailyLimit;
        dc.fillRectangle(12, 79, (fill > 152) ? 152 : fill, 9);

        var sleep = NarrowText.wrapOn(dc, Graphics.FONT_XTINY, sleepText, 168, 168);
        var sleepY = (sleep.size() > 1) ? 99 : 104;
        drawLines(dc, centerX, sleepY, sleep);

        var intakeText = Lang.format(_tplIntake, [dailyIntake.toString(), dailyLimit.toString()])
            + NarrowText.limitMark(dailyIntake, dailyLimit);
        var intakeY = 130;
        if (sleep.size() > 1 || dc.getTextWidthInPixels(intakeText, Graphics.FONT_XTINY)
                > WindowFrame.rowWidth(130, 9)) {
            intakeY = 138;
        }
        drawLines(dc, centerX, intakeY, NarrowText.wrapOn(dc, Graphics.FONT_XTINY, intakeText,
            WindowFrame.rowWidth(intakeY, 9),
            WindowFrame.rowWidth(intakeY + WindowFrame.ROW_PITCH, 9)));
    }

    (:window)
    private function drawLines(dc, x, y, lines) {
        for (var i = 0; i < lines.size(); i++) {
            dc.drawText(x, y + i * WindowFrame.ROW_PITCH, Graphics.FONT_XTINY,
                lines[i], WindowFrame.CENTER);
        }
    }

    // First of the given fonts (largest first) in which the text fits maxWidth;
    // the last one if none does.
    (:plain)
    private function fitFont(dc, text, fonts, maxWidth) {
        for (var i = 0; i < fonts.size() - 1; i++) {
            if (dc.getTextWidthInPixels(text, fonts[i]) <= maxWidth) { return fonts[i]; }
        }
        return fonts[fonts.size() - 1];
    }
}
