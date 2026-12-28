import Toybox.WatchUi;
import Toybox.Graphics;
import Toybox.Application;
import Toybox.Time;

class LogView extends WatchUi.View {

    // Index into the rendered (newest-first) list. Default 0 = most recent dose.
    var selectedIndex;

    // Cached array of _doses indices in rendered (newest-first) order.
    // Rebuilt every onUpdate from caffeineModel.getTodayLogIndices.
    var dayIndices;

    // Cached array of dose dicts in rendered (newest-first) order, parallel to dayIndices.
    var dayDoses;

    // Layout, in percent of the screen; drawing and indexAt share it.
    (:plain) private const LIST_TOP_PCT = 28;
    (:plain) private const LIST_BOTTOM_PCT = 82;
    (:plain) private const ROW_HEIGHT_PCT = 10;

    private var _sTitle;
    private var _sEmpty;
    private var _sAm;
    private var _sPm;

    function initialize() {
        View.initialize();
        selectedIndex = 0;
        dayIndices = [];
        dayDoses = [];
        _sTitle = loadTitle();
        _sEmpty = WatchUi.loadResource(Rez.Strings.NoDrinksToday);
        _sAm = WatchUi.loadResource(Rez.Strings.TimeAM);
        _sPm = WatchUi.loadResource(Rez.Strings.TimePM);
    }

    (:plain)
    private function loadTitle() {
        return WatchUi.loadResource(Rez.Strings.TitleLog);
    }

    (:window)
    private function loadTitle() {
        return WatchUi.loadResource(Rez.Strings.NarrowToday);
    }

    function onUpdate(dc) {
        var app = Application.getApp();
        var now = Time.now().value();
        var height = dc.getHeight();

        drawHeader(dc, app.caffeineModel, now);
        if (app.caffeineModel == null) { return; }

        // Build newest-first caches from chronological-ascending model indices.
        var ascIndices = app.caffeineModel.getTodayLogIndices(now);
        var doses = app.caffeineModel.getDoses();
        dayIndices = [];
        dayDoses = [];
        for (var i = ascIndices.size() - 1; i >= 0; i--) {
            dayIndices.add(ascIndices[i]);
            dayDoses.add(doses[ascIndices[i]]);
        }

        if (dayDoses.size() == 0) {
            selectedIndex = 0;
            drawEmpty(dc);
            return;
        }

        // Re-clamp selectedIndex if mutations shrank the list.
        if (selectedIndex >= dayDoses.size()) {
            selectedIndex = dayDoses.size() - 1;
        }
        if (selectedIndex < 0) { selectedIndex = 0; }

        var maxVisible = visibleRows(height);
        var first = scrollStart(height);

        for (var i = 0; first + i < dayDoses.size() && i < maxVisible; i++) {
            var dose = dayDoses[first + i];
            var y = rowTop(height) + i * rowPitch(height);

            var timeStr = Util.formatTime(dose[:time], _sAm, _sPm);
            var mgStr = Util.formatMg(dose[:mg]) + "mg";
            var name = dose.hasKey(:name) && !dose[:name].equals("") ? dose[:name] : Util.formatMg(dose[:mg]) + "mg";
            var line = RowFit.line(dc, Graphics.FONT_XTINY, timeStr, name, mgStr, y);
            drawRow(dc, y, line, first + i == selectedIndex);
        }

        drawArrows(dc, height, first > 0, first + maxVisible < dayDoses.size());
    }

    (:plain)
    private function drawHeader(dc, model, now) {
        dc.setColor(Colors.BG, Colors.BG);
        dc.clear();

        dc.setColor(Colors.TEXT_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(dc.getWidth() / 2, dc.getHeight() * 18 / 100, Graphics.FONT_XTINY,
            _sTitle, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Instinct 2 / 2X: the title and today's total beside the round window.
    (:window)
    private function drawHeader(dc, model, now) {
        var level = 0.0;
        var total = "";
        if (model != null) {
            level = model.getCurrentLevel(now);
            total = WindowFrame.dayTotal(model.getDailyIntake(now));
        }
        WindowFrame.draw(dc, level, _sTitle, total);
    }

    (:plain)
    private function drawEmpty(dc) {
        dc.setColor(Colors.TEXT_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(dc.getWidth() / 2, dc.getHeight() / 2, Graphics.FONT_SMALL,
            _sEmpty, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    (:window)
    private function drawEmpty(dc) {
        WindowFrame.drawMessage(dc, _sEmpty);
    }

    (:plain)
    private function drawRow(dc, y, line, isSelected) {
        var width = dc.getWidth();
        var lineHeight = rowPitch(dc.getHeight());
        if (isSelected) {
            var inset = width * 10 / 100;
            dc.setColor(Colors.TRACK, Colors.BG);
            dc.fillRectangle(inset, y - lineHeight / 2, width - 2 * inset, lineHeight);
        }
        dc.setColor(Colors.TEXT_PRIMARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(width / 2, y, Graphics.FONT_XTINY,
            line, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    (:window)
    private function drawRow(dc, y, line, isSelected) {
        WindowFrame.drawRow(dc, y, line, isSelected);
    }

    // There is no room above the first row, so while the list is scrolled
    // the scroll-up arrow takes the title's place.
    (:plain)
    private function drawArrows(dc, height, up, down) {
        var width = dc.getWidth();
        var lineHeight = rowPitch(height);
        var listTop = rowTop(height);
        if (up) {
            dc.setColor(Colors.BG, Colors.BG);
            dc.fillRectangle(0, 0, width, listTop - lineHeight / 2);
            ListArrows.draw(dc, width / 2, height * 18 / 100, height, true);
        }
        if (down) {
            ListArrows.draw(dc, width / 2, listTop + visibleRows(height) * lineHeight, height, false);
        }
    }

    (:window)
    private function drawArrows(dc, height, up, down) {
        WindowFrame.drawArrows(dc, up, down);
    }

    // Row index (into dayDoses) under a tap at y on a screen height pixels
    // tall; -1 when the tap is above, below or past the end of the list.
    function indexAt(y, height) {
        var lineHeight = rowPitch(height);
        var top = rowTop(height) - lineHeight / 2; // rows are centred on their y
        if (y < top || lineHeight <= 0) { return -1; }
        var slot = (y - top) / lineHeight;
        var idx = scrollStart(height) + slot;
        return (slot < visibleRows(height) && idx < dayDoses.size()) ? idx : -1;
    }

    // -1 / 1 when a tap at y hits the scroll-up arrow (above the rows, in the
    // title's place) or the scroll-down arrow (below the rows), each only while
    // rows are hidden that way; 0 otherwise.
    function arrowAt(y, height) {
        var lineHeight = rowPitch(height);
        var top = rowTop(height) - lineHeight / 2;
        var visible = visibleRows(height);
        var first = scrollStart(height);
        if (y < top) { return (first > 0) ? -1 : 0; }
        if (y >= top + visible * lineHeight) { return (first + visible < dayDoses.size()) ? 1 : 0; }
        return 0;
    }

    // Scroll a page (direction -1 up, 1 down) and leave the cursor on the
    // last row shown, so the list window follows it.
    function scrollPage(direction, height) {
        var visible = visibleRows(height);
        var count = dayDoses.size();
        var start = scrollStart(height) + direction * visible;
        if (start > count - visible) { start = count - visible; }
        if (start < 0) { start = 0; }
        var sel = start + visible - 1;
        if (sel > count - 1) { sel = count - 1; }
        if (sel < 0) { sel = 0; }
        selectedIndex = sel;
        WatchUi.requestUpdate();
    }

    // First row shown, so that selectedIndex is visible.
    function scrollStart(height) {
        var visible = visibleRows(height);
        return (selectedIndex >= visible) ? selectedIndex - visible + 1 : 0;
    }

    // Center of the first row, distance between rows and rows shown; drawing,
    // indexAt, arrowAt and scrolling share them.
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

    // Move the cursor by delta rows (clamped). Called by LogDelegate on UP/DOWN.
    function moveSelection(delta) {
        var newIndex = selectedIndex + delta;
        if (newIndex < 0) { newIndex = 0; }
        if (newIndex >= dayDoses.size()) { newIndex = dayDoses.size() - 1; }
        if (newIndex != selectedIndex) {
            selectedIndex = newIndex;
            WatchUi.requestUpdate();
        }
    }

    // Return the master _doses index for the currently-selected row, or -1 if empty.
    function getSelectedDoseIndex() {
        if (dayDoses.size() == 0) { return -1; }
        if (selectedIndex < 0 || selectedIndex >= dayIndices.size()) { return -1; }
        return dayIndices[selectedIndex];
    }
}
