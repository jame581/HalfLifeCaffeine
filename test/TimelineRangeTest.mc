import Toybox.Test;
import Toybox.Time;
import Toybox.Lang;

(:test)
function testTimelineRangeIndexValid(logger) {
    return TimelineView.rangeIndex(0) == 0
        && TimelineView.rangeIndex(1) == 1
        && TimelineView.rangeIndex(2) == 2;
}

(:test)
function testTimelineRangeIndexFallsBackToDefault(logger) {
    return TimelineView.rangeIndex(null) == 1
        && TimelineView.rangeIndex(-1) == 1
        && TimelineView.rangeIndex(3) == 1
        && TimelineView.rangeIndex(1.0) == 1
        && TimelineView.rangeIndex("2") == 1;
}

(:test)
function testTimelineNextRangeWraps(logger) {
    return TimelineView.nextRange(0) == 1
        && TimelineView.nextRange(1) == 2
        && TimelineView.nextRange(2) == 0;
}

(:test)
function testTimelineRangesTable(logger) {
    var r = TimelineView.RANGES;
    return r.size() == 3
        && r[0][0] == 2 && r[0][1] == 4 && r[0][2] == 10
        && r[1][0] == 4 && r[1][1] == 8 && r[1][2] == 15
        && r[2][0] == 6 && r[2][1] == 12 && r[2][2] == 20;
}

// The curve is a flat list of levels, one per step from -past to +future;
// sample i sits at minute -past*60 + i*step, so index past*60/step is "now".
(:test)
function testTimelineBuildCurveSamples(logger) {
    var model = new CaffeineModel();
    var now = Time.now().value();
    model.addDose(100, now, "Test");
    var curve = TimelineView.buildCurve(model, now, 4, 8, 15);
    var nowIdx = 4 * 60 / 15;
    return curve.size() == (4 + 8) * 60 / 15 + 1
        && curve[nowIdx] >= 99 && curve[nowIdx] <= 101
        && curve[0] == 0
        && curve[curve.size() - 1] < curve[nowIdx]
        && curve[nowIdx] instanceof Lang.Float;
}

// Every step must divide both windows: the "now" sample, the polygon's
// edges and the axis labels assume sample minutes land on whole steps.
(:test)
function testTimelineRangesDivideEvenly(logger) {
    var r = TimelineView.RANGES;
    for (var i = 0; i < r.size(); i++) {
        if ((r[i][0] * 60) % r[i][2] != 0 || (r[i][1] * 60) % r[i][2] != 0) { return false; }
    }
    return true;
}

// Each sample must equal the model's own level at that minute: doses before
// the window, on a sample, between samples, two in one step, and out of order.
(:test)
function testTimelineCurveMatchesModel(logger) {
    var model = new CaffeineModel();
    var now = Time.now().value();
    model.addDose(95, now - 100 * 60, "between samples");
    model.addDose(200, now - 9 * 3600, "before the window");
    model.addDose(63, now - 60 * 60, "on a sample");
    model.addDose(30, now - 97 * 60, "same step as the first");
    model.addDose(80, now - 4 * 3600, "on the first sample");
    var curve = TimelineView.buildCurve(model, now, 4, 8, 15);
    for (var i = 0; i < curve.size(); i++) {
        var want = model.getCurrentLevel(now + (-240 + i * 15) * 60);
        var diff = curve[i] - want;
        if (diff > 0.05 || diff < -0.05) {
            logger.debug("sample " + i + ": " + curve[i] + ", model " + want);
            return false;
        }
    }
    return true;
}

// Counts full level sums (one decay per dose each).
(:test)
class CountingModel extends CaffeineModel {
    var levelSums = 0;

    function initialize() {
        CaffeineModel.initialize();
    }

    function getCurrentLevel(epoch) {
        levelSums += 1;
        return CaffeineModel.getCurrentLevel(epoch);
    }
}

// One level sum per sample crashed the Timeline with "Watchdog Tripped" at 24
// recent drinks on fenix 6 (also FR245, FR255, Enduro: same limit). Unit tests
// run without that limit, so count the sums instead.
(:test)
function testTimelineCurveDoesNotSumEverySample(logger) {
    var model = new CountingModel();
    var now = Time.now().value();
    for (var i = 0; i < 24; i++) { model.addDose(95, now - i * 3000, "Test"); }
    TimelineView.buildCurve(model, now, 4, 8, 15);
    logger.debug("level sums: " + model.levelSums);
    return model.levelSums <= 1;
}

(:test)
function testTimelineDoseMarksDoNotSumEveryDose(logger) {
    var model = new CountingModel();
    var now = Util.midnightEpochFor(Time.now().value()) + 72000; // 20:00, so all doses are today
    for (var i = 0; i < 24; i++) { model.addDose(95, now - i * 600, "Test"); }
    var marks = TimelineView.buildDoseMarks(model, now, 6);
    logger.debug("level sums: " + model.levelSums);
    return marks.size() == 24 && model.levelSums <= 1;
}

// A mark sits on the model's level at the dose's own time, whatever the order
// the doses were logged in; doses before the window get no mark.
(:test)
function testTimelineDoseMarksMatchModel(logger) {
    var model = new CaffeineModel();
    var now = Util.midnightEpochFor(Time.now().value()) + 72000; // 20:00, so all doses are today
    var ago = [30, 200, 95, 95, 240, 241, 600];
    for (var i = 0; i < ago.size(); i++) { model.addDose(40 + i * 10, now - ago[i] * 60, "Test"); }
    var marks = TimelineView.buildDoseMarks(model, now, 4);
    var seen = {};
    for (var i = 0; i < marks.size(); i++) {
        var minute = marks[i][0];
        var diff = marks[i][1] - model.getCurrentLevel(now + minute * 60);
        if (diff > 0.05 || diff < -0.05) {
            logger.debug("mark at " + minute + ": " + marks[i][1]);
            return false;
        }
        seen.put(minute, true);
    }
    return seen.size() == 4 && seen.hasKey(-30) && seen.hasKey(-95)
        && seen.hasKey(-200) && seen.hasKey(-240);
}
