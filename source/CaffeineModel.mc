import Toybox.Math;

(:glance)
class CaffeineModel {

    // Half-life of caffeine in seconds — default 5.7 hours (20520s).
    // Mutable so callers can inject a user-configured value via setHalfLifeSeconds.
    private var _halfLifeSeconds;
    // Doses older than this many half-lives are skipped by the level math
    // (under 0.1 % left: 1 mg of a 1000 mg dose). Decay alone never removes a
    // dose; StorageManager.archiveOldDoses moves old ones out of the model.
    private const SKIP_HALF_LIVES = 10;

    // Array of active doses: each is {:mg => Float, :time => Number, :name => String}
    private var _doses;

    function initialize() {
        _doses = [];
        _halfLifeSeconds = 20520;
    }

    // Set the caffeine half-life used by all decay math. Ignores null or
    // non-positive values (keeps the previous/default half-life).
    function setHalfLifeSeconds(seconds) {
        if (seconds == null) { return; }
        if (seconds <= 0) { return; }
        _halfLifeSeconds = seconds;
    }

    // Doses older than this many half-lives at epoch may leave memory for the
    // archive: under 1 % of each dose is left (under 1 mg up to 128 mg, the
    // tolerance the decay prune had before v1.4.0). Memory is tight on small
    // watches (fenix 6).
    private const ARCHIVE_HALF_LIVES = 7;

    // Earliest dose time that still adds to the level at epoch.
    function getOldestCountedTime(epoch) {
        return epoch - SKIP_HALF_LIVES * _halfLifeSeconds;
    }

    // Earliest dose time worth keeping in memory for the level at epoch.
    function getArchiveCutoff(epoch) {
        return epoch - ARCHIVE_HALF_LIVES * _halfLifeSeconds;
    }

    // Add a new caffeine dose
    function addDose(mg, timeEpoch, name) {
        _doses.add({:mg => mg.toFloat(), :time => timeEpoch, :name => name});
    }

    // Get total caffeine level at any point in time.
    // For historical queries, doses taken after the given time don't count.
    function getCurrentLevel(epoch) {
        var total = 0.0;
        var oldest = getOldestCountedTime(epoch);
        for (var i = 0; i < _doses.size(); i++) {
            var dose = _doses[i];
            if (dose[:time] > epoch || dose[:time] < oldest) { continue; }
            total += decayedAmount(dose[:mg], dose[:time], epoch);
        }
        return total;
    }

    // Levels at count moments, stepSeconds apart, from startEpoch, as Floats.
    // Each dose is added once, at the first moment after it, and the total is
    // carried from one moment to the next. Calling getCurrentLevel for every
    // moment costs moments x doses decays: 24 recent drinks tripped the
    // watchdog on fenix 6 (120000 limit) and crashed the timeline.
    function getLevels(startEpoch, stepSeconds, count) {
        var levels = [];
        for (var i = 0; i < count; i++) { levels.add(0.0); }
        var oldest = getOldestCountedTime(startEpoch);
        for (var i = 0; i < _doses.size(); i++) {
            var time = _doses[i][:time];
            if (time < oldest) { continue; }
            var at = (time <= startEpoch) ? 0 : (time - startEpoch + stepSeconds - 1) / stepSeconds;
            if (at >= count) { continue; }
            levels[at] += decayedAmount(_doses[i][:mg], time, startEpoch + at * stepSeconds);
        }
        var keep = decayedAmount(1.0, 0, stepSeconds);
        for (var i = 1; i < count; i++) {
            levels[i] += levels[i - 1] * keep;
        }
        return levels;
    }

    // Level at atEpoch if one more dose of mg were taken at doseEpoch.
    // Pure: _doses is not changed. Used by the Add Drink menu's bedtime preview.
    function getLevelWithDose(atEpoch, mg, doseEpoch) {
        var level = getCurrentLevel(atEpoch);
        if (doseEpoch <= atEpoch) {
            level += decayedAmount(mg, doseEpoch, atEpoch);
        }
        return level;
    }

    // Get total caffeine consumed today (sum of original doses, not decayed)
    function getDailyIntake(nowEpoch) {
        var todayStart = getMidnightEpoch(nowEpoch);
        var total = 0;
        for (var i = 0; i < _doses.size(); i++) {
            var dose = _doses[i];
            if (dose[:time] >= todayStart) {
                total += dose[:mg].toNumber();
            }
        }
        return total;
    }

    // Get minutes until total caffeine drops below safeLevel mg
    // Returns 0 if already below
    function getMinutesToSafe(nowEpoch, safeLevel) {
        var currentLevel = getCurrentLevel(nowEpoch);
        if (currentLevel <= safeLevel) {
            return 0;
        }
        // Binary search: check in 1-minute increments over next 24 hours
        var low = 0;
        var high = 1440; // 24 hours in minutes
        while (low < high) {
            var mid = ((low + high) / 2).toNumber();
            var futureEpoch = nowEpoch + (mid * 60);
            var futureLevel = getCurrentLevel(futureEpoch);
            if (futureLevel <= safeLevel) {
                high = mid;
            } else {
                low = mid + 1;
            }
        }
        return low;
    }

    // Get array of projected levels for the next `hours` hours, sampled every 30 min
    // Returns array of {:minutesFromNow => Number, :mg => Float}
    function getProjection(nowEpoch, hours) {
        var points = [];
        var intervalMinutes = 30;
        var totalMinutes = hours * 60;
        for (var m = 0; m <= totalMinutes; m += intervalMinutes) {
            var futureEpoch = nowEpoch + (m * 60);
            points.add({:minutesFromNow => m, :mg => getCurrentLevel(futureEpoch)});
        }
        return points;
    }

    // Remove the dose at the given _doses index. Out-of-bounds index is a no-op.
    function removeDoseAt(doseIndex) {
        if (doseIndex < 0 || doseIndex >= _doses.size()) { return; }
        var kept = [];
        for (var i = 0; i < _doses.size(); i++) {
            if (i != doseIndex) {
                kept.add(_doses[i]);
            }
        }
        _doses = kept;
    }

    // Adjust the :time field of dose at the given _doses index by offsetSeconds (signed).
    // The result is clamped to <= nowEpoch (no future doses). Negative offsets crossing
    // midnight are allowed (caller re-evaluates day-membership).
    // Returns the resulting :time, or -1 if the index is out of bounds.
    function adjustDoseTime(doseIndex, offsetSeconds, nowEpoch) {
        if (doseIndex < 0 || doseIndex >= _doses.size()) { return -1; }
        var newTime = _doses[doseIndex][:time] + offsetSeconds;
        if (newTime > nowEpoch) {
            newTime = nowEpoch;
        }
        _doses[doseIndex][:time] = newTime;
        return newTime;
    }

    // Get all doses (for storage serialization)
    function getDoses() {
        return _doses;
    }

    // Load doses from storage (deserialization)
    function setDoses(doses) {
        _doses = doses;
    }

    // Get today's drink log: array of {:mg, :time} for doses logged today
    function getTodayLog(nowEpoch) {
        var todayStart = getMidnightEpoch(nowEpoch);
        var log = [];
        for (var i = 0; i < _doses.size(); i++) {
            var dose = _doses[i];
            if (dose[:time] >= todayStart) {
                log.add(dose);
            }
        }
        return log;
    }

    // Return _doses indices for doses falling on today's local day, sorted by :time ascending.
    // Used by LogView to translate cursor position → master _doses index safely.
    function getTodayLogIndices(nowEpoch) {
        var todayStart = getMidnightEpoch(nowEpoch);
        var pairs = [];
        for (var i = 0; i < _doses.size(); i++) {
            if (_doses[i][:time] >= todayStart) {
                pairs.add([i, _doses[i][:time]]);
            }
        }
        // Insertion sort by time (n is small — ~10 doses/day worst case).
        for (var i = 1; i < pairs.size(); i++) {
            var cur = pairs[i];
            var j = i - 1;
            while (j >= 0 && pairs[j][1] > cur[1]) {
                pairs[j + 1] = pairs[j];
                j -= 1;
            }
            pairs[j + 1] = cur;
        }
        var indices = [];
        for (var i = 0; i < pairs.size(); i++) {
            indices.add(pairs[i][0]);
        }
        return indices;
    }

    // What is left at nowEpoch of originalMg at doseTimeEpoch
    function decayedAmount(originalMg, doseTimeEpoch, nowEpoch) {
        var elapsedSeconds = nowEpoch - doseTimeEpoch;
        if (elapsedSeconds <= 0) {
            return originalMg;
        }
        // mg * e^(decay_constant * elapsed_seconds)
        // equivalent to: mg * 0.5^(elapsed / half_life)
        var remaining = originalMg * Math.pow(0.5, elapsedSeconds.toFloat() / _halfLifeSeconds.toFloat());
        return remaining;
    }

    // Get epoch seconds for midnight today (local time)
    private function getMidnightEpoch(nowEpoch) {
        return Util.midnightEpochFor(nowEpoch);
    }
}
