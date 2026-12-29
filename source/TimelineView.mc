import Toybox.Lang;
import Toybox.WatchUi;
import Toybox.Graphics;
import Toybox.Application;
import Toybox.Time;

class TimelineView extends WatchUi.View {

    // Graph windows: hours past, hours future, sample step in minutes.
    // The step grows with the window so a redraw costs about the same.
    // static var, not const: a class const is not reachable from a static
    // function or as TimelineView.RANGES (Symbol Not Found at runtime).
    static var RANGES = [[2, 4, 10], [4, 8, 15], [6, 12, 20]];
    static var DEFAULT_RANGE = 1;
    static var RANGE_KEY = "timelineRange";

    // Index into RANGES from a stored value; anything unexpected means the default.
    static function rangeIndex(stored) {
        if (stored instanceof Lang.Number && stored >= 0 && stored < RANGES.size()) {
            return stored;
        }
        return DEFAULT_RANGE;
    }

    static function nextRange(index) {
        return (index + 1) % RANGES.size();
    }

    // Levels from -pastHours to +futureHours every stepMin minutes, as a flat
    // list of Floats: sample i is at minute -pastHours*60 + i*stepMin. A list of
    // {:minutes, :mg} dictionaries cost ~6.7 KB on fenix 6, which a debug build
    // could not afford.
    static function buildCurve(model, now, pastHours, futureHours, stepMin) {
        return model.getLevels(now - pastHours * 3600, stepMin * 60,
            (pastHours + futureHours) * 60 / stepMin + 1);
    }

    // Today's doses in the past window, oldest first, as [minutes from now,
    // level at that time]. The level is carried from dose to dose; a full sum
    // for each one runs into the watchdog (see CaffeineModel.getLevels).
    static function buildDoseMarks(model, now, pastHours) {
        var marks = [];
        var doses = model.getDoses();
        var order = model.getTodayLogIndices(now);
        var from = now - pastHours * 3600;
        var level = null;
        var at = 0;
        for (var i = 0; i < order.size(); i++) {
            var time = doses[order[i]][:time];
            if (time < from || time > now) { continue; }
            if (level == null) {
                // Just before the first dose, so that it is not counted twice.
                at = time - 1;
                level = model.getCurrentLevel(at);
            }
            level = model.decayedAmount(level, at, time) + doses[order[i]][:mg];
            // Doses at the same moment share one mark, at their joint level.
            if (time == at) { marks[marks.size() - 1][1] = level; }
            else { marks.add([(time - now) / 60, level]); }
            at = time;
        }
        return marks;
    }

    // Graph geometry, set in onUpdate
    private var _graphLeft;
    private var _graphRight;
    private var _graphTop;
    private var _graphBottom;
    private var _graphWidth;
    private var _graphHeight;
    private var _maxMg;
    (:plain) private var _levelY;

    private var _sTitle;
    private var _sNow;
    (:plain) private var _tplNowLevel;
    private var _unitHour;

    private var _rangeIndex;
    private var _pastHours;
    private var _futureHours;
    private var _stepMin;

    function initialize() {
        View.initialize();
        _sNow = WatchUi.loadResource(Rez.Strings.TimelineNow);
        _unitHour = WatchUi.loadResource(Rez.Strings.UnitHour);
        loadLabels();
        applyRange(rangeIndex(Application.Storage.getValue(RANGE_KEY)));
    }

    (:plain)
    private function loadLabels() {
        _sTitle = WatchUi.loadResource(Rez.Strings.TitleTimeline);
        _tplNowLevel = WatchUi.loadResource(Rez.Strings.TimelineNowLevel);
    }

    (:window)
    private function loadLabels() {
        _sTitle = WatchUi.loadResource(Rez.Strings.NarrowTimeline);
    }

    private function applyRange(index) {
        _rangeIndex = index;
        _pastHours = RANGES[index][0];
        _futureHours = RANGES[index][1];
        _stepMin = RANGES[index][2];
    }

    // SELECT on the timeline: next window, remembered for next time.
    function cycleRange() {
        applyRange(nextRange(_rangeIndex));
        Application.Storage.setValue(RANGE_KEY, _rangeIndex);
        WatchUi.requestUpdate();
    }

    function onUpdate(dc) {
        var app = Application.getApp();
        var now = Time.now().value();
        var width = dc.getWidth();
        var height = dc.getHeight();

        drawTitle(dc, app, now, width, height);
        if (app.caffeineModel == null) { return; }

        placeGraph(dc, width, height);
        _graphWidth = _graphRight - _graphLeft;
        _graphHeight = _graphBottom - _graphTop;

        var curve = buildCurve(app.caffeineModel, now, _pastHours, _futureHours, _stepMin);
        var totalMinutes = (_pastHours + _futureHours) * 60;

        // Y-axis scale (headroom above max). The floor is the sleep-safe level,
        // so its dashed line always fits, even with no caffeine.
        var safeMg = Util.getSleepSafeMg().toFloat();
        _maxMg = safeMg;
        for (var i = 0; i < curve.size(); i++) {
            if (curve[i] > _maxMg) { _maxMg = curve[i]; }
        }
        _maxMg = _maxMg * 1.15;

        drawAxes(dc);
        drawAreaFill(dc, curve, totalMinutes);
        drawThresholdLine(dc, safeMg);
        drawBedtimeMarker(dc, now);
        drawCurve(dc, curve, totalMinutes);
        drawNowMarker(dc);
        drawDoseMarkers(dc, app.caffeineModel, now, totalMinutes);
        drawTimeLabels(dc, totalMinutes);
        drawCurrentLevel(dc, width, height, curve);
    }

    (:plain)
    private function drawTitle(dc, app, now, width, height) {
        dc.setColor(Colors.BG, Colors.BG);
        dc.clear();

        // Title
        dc.setColor(Colors.TEXT_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(width / 2, height * 16 / 100, Graphics.FONT_XTINY,
            _sTitle, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    (:window)
    private function drawTitle(dc, app, now, width, height) {
        var level = (app.caffeineModel != null) ? app.caffeineModel.getCurrentLevel(now) : 0.0;
        WindowFrame.draw(dc, level, _sTitle, "");
    }

    (:plain)
    private function placeGraph(dc, width, height) {
        _graphLeft = width * 18 / 100;
        _graphRight = width * 82 / 100;
        _graphTop = height * 28 / 100;
        _graphBottom = height * 74 / 100;

        // Below the graph sit the axis labels and then the current-level line.
        // Where the font is tall for the screen (small MIP watches) the two
        // collide, so lift the graph just enough to stack them.
        var fontH = dc.getFontHeight(Graphics.FONT_XTINY);
        _levelY = height * 83 / 100;
        if (_levelY + fontH > height * 95 / 100) { _levelY = height * 95 / 100 - fontH; }
        var maxBottom = _levelY - fontH * 9 / 10 - 8;
        if (_graphBottom > maxBottom) { _graphBottom = maxBottom; }
    }

    // The now marker's triangle reaches 6 px above the graph; the time labels
    // end at y 157, where the cut corners leave x 25 to 150.
    (:window)
    private function placeGraph(dc, width, height) {
        _graphLeft = 36;
        _graphRight = 142;
        _graphTop = WindowFrame.CONTENT_TOP + 6;
        _graphBottom = 136;
    }

    private function drawAxes(dc) {
        dc.setColor(Colors.AXIS, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(_graphLeft, _graphTop, _graphLeft, _graphBottom);
        dc.drawLine(_graphLeft, _graphBottom, _graphRight, _graphBottom);
    }

    private function drawThresholdLine(dc, safeMg) {
        var safeY = _graphBottom - ((safeMg / _maxMg) * _graphHeight).toNumber();
        if (safeY < _graphTop || safeY > _graphBottom) { return; }
        dc.setColor(Colors.WARNING, Graphics.COLOR_TRANSPARENT);
        for (var x = _graphLeft; x < _graphRight; x += 6) {
            dc.drawLine(x, safeY, x + 3, safeY);
        }
    }

    private function drawBedtimeMarker(dc, now) {
        var bedtimeEpoch = Util.getBedtimeEpoch(now);
        var minutesUntilBed = (bedtimeEpoch - now) / 60;
        if (minutesUntilBed <= 0 || minutesUntilBed > _futureHours * 60) { return; }
        var bedX = minutesToX(minutesUntilBed, (_pastHours + _futureHours) * 60);
        dc.setColor(Colors.BEDTIME, Graphics.COLOR_TRANSPARENT);
        for (var y = _graphTop; y < _graphBottom; y += 5) {
            dc.drawLine(bedX, y, bedX, y + 3);
        }
    }

    private function drawNowMarker(dc) {
        var nowX = minutesToX(0, (_pastHours + _futureHours) * 60);
        dc.setColor(Colors.TEXT_PRIMARY, Graphics.COLOR_TRANSPARENT);
        // Vertical line — 2px wide for prominence
        dc.drawLine(nowX, _graphTop, nowX, _graphBottom);
        dc.drawLine(nowX + 1, _graphTop, nowX + 1, _graphBottom);
        // Downward-pointing triangle at the top of the line
        var triangle = [
            [nowX - 4, _graphTop - 6],
            [nowX + 5, _graphTop - 6],
            [nowX, _graphTop - 1]
        ];
        dc.fillPolygon(triangle);
    }

    (:plain)
    private function drawAreaFill(dc, curve, totalMinutes) {
        // Fill area under curve with darker shade of accent for depth
        var poly = [];
        for (var i = 0; i < curve.size(); i++) {
            poly.add([minutesToX(sampleMinute(i), totalMinutes), mgToY(curve[i])]);
        }
        // Close the polygon along the baseline
        poly.add([minutesToX(sampleMinute(curve.size() - 1), totalMinutes), _graphBottom]);
        poly.add([minutesToX(sampleMinute(0), totalMinutes), _graphBottom]);
        dc.setColor(0x1B4D3E, Colors.BG); // dim accent shadow under curve
        dc.fillPolygon(poly);
    }

    // A fill would hide the curve on a 1-bit screen.
    (:window)
    private function drawAreaFill(dc, curve, totalMinutes) {
    }

    private function drawCurve(dc, curve, totalMinutes) {
        dc.setColor(Colors.ACCENT, Graphics.COLOR_TRANSPARENT);
        if (dc has :setAntiAlias) { dc.setAntiAlias(true); } // missing on Instinct 2
        for (var i = 1; i < curve.size(); i++) {
            dc.drawLine(
                minutesToX(sampleMinute(i - 1), totalMinutes), mgToY(curve[i - 1]),
                minutesToX(sampleMinute(i), totalMinutes), mgToY(curve[i])
            );
        }
        if (dc has :setAntiAlias) { dc.setAntiAlias(false); } // missing on Instinct 2
    }

    private function drawDoseMarkers(dc, model, now, totalMinutes) {
        var marks = buildDoseMarks(model, now, _pastHours);
        dc.setColor(Colors.TEXT_PRIMARY, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < marks.size(); i++) {
            dc.fillCircle(minutesToX(marks[i][0], totalMinutes), mgToY(marks[i][1]), 3);
        }
    }

    private function drawTimeLabels(dc, totalMinutes) {
        dc.setColor(Colors.TEXT_DIM, Graphics.COLOR_TRANSPARENT);
        var labelY = _graphBottom + 8;
        var labels = [
            [-_pastHours * 60, "-" + _pastHours + _unitHour],
            [0, _sNow],
            [_futureHours * 60 / 2, "+" + (_futureHours / 2) + _unitHour],
            [_futureHours * 60, "+" + _futureHours + _unitHour]
        ];
        drawLabelRow(dc, labels, labelY, totalMinutes);
    }

    (:plain)
    private function drawLabelRow(dc, labels, labelY, totalMinutes) {
        for (var i = 0; i < labels.size(); i++) {
            var lx = minutesToX(labels[i][0], totalMinutes);
            dc.drawText(lx, labelY, Graphics.FONT_XTINY,
                labels[i][1], Graphics.TEXT_JUSTIFY_CENTER);
        }
    }

    (:window)
    private function drawLabelRow(dc, labels, labelY, totalMinutes) {
        var xs = [];
        var widths = [];
        var firstX = 0;
        var firstWidth = 0;
        for (var i = 0; i < labels.size(); i++) {
            var x = minutesToX(labels[i][0], totalMinutes);
            var w = dc.getTextWidthInPixels(labels[i][1], Graphics.FONT_XTINY);
            if (i == 0) { firstX = x; firstWidth = w; }
            if (i == 1) { x = nowLabelX(x, w, firstX, firstWidth); }
            xs.add(x);
            widths.add(w);
        }
        var show = visibleLabels(xs, widths);
        for (var i = 0; i < labels.size(); i++) {
            if (!show[i]) { continue; }
            dc.drawText(xs[i], _graphBottom + 12, Graphics.FONT_XTINY, labels[i][1], WindowFrame.CENTER);
        }
    }

    // Center of the "now" label: under the marker, or as far right of it as a
    // long word (French "maint.") needs to leave 3 px after the first label.
    (:window)
    static function nowLabelX(x, width, firstX, firstWidth) {
        var min = firstX + firstWidth / 2 + 3 + width / 2;
        return (x < min) ? min : x;
    }

    // Which of the four labels to draw: all, but the half-way one (index 2)
    // only with 3 px free on both sides. xs are the labels' centers.
    (:window)
    static function visibleLabels(xs, widths) {
        var left = xs[2] - widths[2] / 2 - (xs[1] + widths[1] / 2);
        var right = xs[3] - widths[3] / 2 - (xs[2] + widths[2] / 2);
        return [true, true, left >= 3 && right >= 3, true];
    }

    (:plain)
    private function drawCurrentLevel(dc, width, height, curve) {
        // The "now" sample: every step divides the past window evenly.
        var currentMg = curve[_pastHours * 60 / _stepMin];
        dc.setColor(Colors.TEXT_PRIMARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(width / 2, _levelY, Graphics.FONT_XTINY,
            Lang.format(_tplNowLevel, [Util.formatMg(currentMg)]), Graphics.TEXT_JUSTIFY_CENTER);
    }

    // The round window shows the level.
    (:window)
    private function drawCurrentLevel(dc, width, height, curve) {
    }

    // Minute offset from now of curve sample i.
    private function sampleMinute(i) {
        return -_pastHours * 60 + i * _stepMin;
    }

    // minutes: offset from now, -_pastHours*60 .. +_futureHours*60
    // totalMinutes: the whole window, (_pastHours + _futureHours) * 60
    private function minutesToX(minutes, totalMinutes) {
        return _graphLeft + (((minutes + _pastHours * 60).toFloat() / totalMinutes) * _graphWidth).toNumber();
    }

    private function mgToY(mg) {
        return _graphBottom - ((mg.toFloat() / _maxMg) * _graphHeight).toNumber();
    }
}
