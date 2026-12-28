import Toybox.WatchUi;
import Toybox.Graphics;
import Toybox.Time;
import Toybox.Lang;

(:glance)
class GlanceView extends WatchUi.GlanceView {

    // Loaded once; every string here is scope="glance" in the resources.
    private var _sClear;
    private var _tplSafeIn;
    private var _tplSafeAt;
    private var _tplSafeTomorrow;
    private var _sAm;
    private var _sPm;
    private var _unitHour;
    private var _unitMinute;

    function initialize() {
        GlanceView.initialize();
        _sClear = WatchUi.loadResource(Rez.Strings.Clear);
        _tplSafeIn = WatchUi.loadResource(Rez.Strings.GlanceSafeIn);
        _tplSafeAt = WatchUi.loadResource(Rez.Strings.GlanceSafeAt);
        _tplSafeTomorrow = WatchUi.loadResource(Rez.Strings.GlanceSafeTomorrow);
        _sAm = WatchUi.loadResource(Rez.Strings.TimeAM);
        _sPm = WatchUi.loadResource(Rez.Strings.TimePM);
        _unitHour = WatchUi.loadResource(Rez.Strings.UnitHour);
        _unitMinute = WatchUi.loadResource(Rez.Strings.UnitMinute);
    }

    function onUpdate(dc) {
        Colors.applyTheme();
        var now = Time.now().value();

        // Glance process doesn't share state with the full-view app,
        // so instantiate model+storage locally and read doses fresh.
        var storage = new StorageManager();
        var model = new CaffeineModel();
        model.setHalfLifeSeconds(Util.getHalfLifeSeconds());
        model.setDoses(storage.loadDosesSince(model.getOldestCountedTime(now)));

        var level = model.getCurrentLevel(now);
        var intake = model.getDailyIntake(now);
        var limit = Util.getDailyLimit();
        var numText = Util.formatMg(level);

        var statusText = _sClear;
        if (level >= 1.0) {
            var minutesToSafe = model.getMinutesToSafe(now, Util.getSleepSafeMg());
            var kind = Util.safeSleepKind(level, minutesToSafe);
            if (kind == 2) {
                statusText = Lang.format(_tplSafeIn,
                    [Util.formatDuration(minutesToSafe, _unitHour, _unitMinute) + "+"]);
            } else if (kind == 1 && Util.getSleepTimeFormat() == 0) {
                var safeAt = now + minutesToSafe * 60;
                statusText = Lang.format(Util.isNextLocalDay(now, safeAt) ? _tplSafeTomorrow : _tplSafeAt,
                    [Util.formatTime(safeAt, _sAm, _sPm)]);
            } else if (kind == 1) {
                statusText = Lang.format(_tplSafeIn,
                    [Util.formatDuration(minutesToSafe, _unitHour, _unitMinute)]);
            }
        }

        drawTile(dc, numText, statusText, intake, limit);
    }

    // Instinct 2 / 2X: the round window's ring hides everything right of x 98,
    // and the top left corner is cut off. Two short status lines instead of one.
    (:window)
    private function drawTile(dc, numText, statusText, intake, limit) {
        var vcenter = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.setColor(Colors.TEXT_PRIMARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(6, 10, Graphics.FONT_GLANCE_NUMBER, numText, vcenter);

        var x = 10 + dc.getTextWidthInPixels(numText, Graphics.FONT_GLANCE_NUMBER);
        var unit = "mg" + NarrowText.limitMark(intake, limit);
        if (x + dc.getTextWidthInPixels(unit, Graphics.FONT_XTINY) > 88) { unit = "mg"; }
        dc.drawText(x, 10, Graphics.FONT_XTINY, unit, vcenter);

        dc.drawRectangle(0, 22, 86, 4);
        var fill = 86 * intake / limit;
        dc.fillRectangle(0, 22, (fill > 86) ? 86 : fill, 4);

        var lines = NarrowText.wrapOn(dc, Graphics.FONT_XTINY, statusText, 88, 98);
        for (var i = 0; i < lines.size(); i++) {
            dc.drawText(0, 35 + i * 17, Graphics.FONT_XTINY, lines[i], vcenter);
        }
    }

    (:plain)
    private function drawTile(dc, numText, statusText, intake, limit) {
        var h = dc.getHeight();
        var numY = h * 32 / 100;

        // Big caffeine number — FONT_GLANCE_NUMBER is digit-only on some
        // smaller fenix devices (fenix 7S in particular renders 'm' and 'g'
        // glyphs as missing-glyph boxes), so the "mg" suffix is drawn
        // separately in FONT_GLANCE.
        dc.setColor(Colors.ACCENT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(0, numY, Graphics.FONT_GLANCE_NUMBER,
            numText, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        var numWidth = dc.getTextWidthInPixels(numText, Graphics.FONT_GLANCE_NUMBER);
        dc.drawText(numWidth + 4, numY, Graphics.FONT_GLANCE,
            "mg", Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        // Status line. Long durations in the longer languages run past the
        // edge of the glance; step down a font size when they do.
        var statusFont = Graphics.FONT_GLANCE;
        if (dc.getTextWidthInPixels(statusText, statusFont) > dc.getWidth()) {
            statusFont = Graphics.FONT_XTINY;
        }
        var statusY = h * 72 / 100;

        // Today's intake against the daily limit, in the gap between the
        // number and the status line (same colours as the Summary bar).
        var barH = (h < 60) ? 2 : 3;
        var numBottom = numY + dc.getFontHeight(Graphics.FONT_GLANCE_NUMBER) / 2;
        var statusTop = statusY - dc.getFontHeight(statusFont) / 2;
        var barY = (numBottom + statusTop) / 2 - barH / 2;
        var barW = dc.getWidth();
        dc.setColor(Colors.TRACK, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(0, barY, barW, barH);
        var fillW = barW * intake / limit;
        if (fillW > barW) { fillW = barW; }
        if (fillW > 0) {
            dc.setColor(Util.intakeColor(intake, limit), Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(0, barY, fillW, barH);
        }

        dc.setColor(Colors.TEXT_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(0, statusY, statusFont,
            statusText, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
